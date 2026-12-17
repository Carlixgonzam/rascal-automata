const path = require('path');
const vscode = require('vscode');

const files = path.resolve(__dirname, '..', '..', 'test', 'files');

const snippets = Object.fromEntries(Object.entries(require('../assets/snippets.json')).map(([name, s]) => [s.prefix, name]));

async function until(what, read, seconds) {
  for (let i = 0; i < seconds; i++) {
    const value = await read();
    if (value) {
      return value;
    }
    await new Promise(done => setTimeout(done, 1000));
  }
  throw new Error('timed out waiting for ' + what);
}

async function open(name) {
  const document = await vscode.workspace.openTextDocument(path.join(files, name));
  await vscode.window.showTextDocument(document);
  return document;
}

async function lenses(document) {
  return await vscode.commands.executeCommand('vscode.executeCodeLensProvider', document.uri, 100) || [];
}

async function hints(document) {
  const range = new vscode.Range(0, 0, document.lineCount, 0);
  return await vscode.commands.executeCommand('vscode.executeInlayHintProvider', document.uri, range) || [];
}

exports.run = async function () {
  const errors = await open('errors.auto');
  const found = await until('the diagnostics of errors.auto', () => {
    const list = vscode.languages.getDiagnostics(errors.uri);
    return list.length >= 10 ? list : null;
  }, 600);
  console.log('errors.auto: ' + found.length + ' diagnostics');
  if (!found.some(d => d.message === 'P already goes to Q with 0, so this is not a DFA')) {
    throw new Error('missing the DFA error, got: ' + found.map(d => d.message).join(' | '));
  }

  for (const [name, count] of [['course.auto', 12], ['pda.auto', 4], ['turing.auto', 4], ['grammar.auto', 3], ['simp.auto', 8]]) {
    const document = await open(name);
    const list = await until('the code lenses of ' + name, async () => {
      const got = await lenses(document);
      return got.length >= count ? got : null;
    }, 300);
    const inline = await until('the inlay hints of ' + name, async () => {
      const got = await hints(document);
      return got.length > 0 ? got : null;
    }, 300);
    console.log(name + ': ' + list.length + ' lenses, ' + inline.length + ' hints: '
      + inline.map(h => typeof h.label === 'string' ? h.label.trim() : h.label.map(p => p.value).join('')).join(', '));
  }

  await vscode.commands.executeCommand('automata.openExample', '1-dfa.auto');
  const example = vscode.window.activeTextEditor.document;
  if (!example.isUntitled || example.languageId !== 'automata') {
    throw new Error('the example is not a new automata file: ' + example.uri);
  }
  const buttons = await until('the code lenses of the example', async () => {
    const got = await lenses(example);
    return got.length >= 6 ? got : null;
  }, 300);
  console.log('1-dfa.auto as ' + example.uri + ': ' + buttons.length + ' lenses, ' + (await hints(example)).length + ' hints');
  await vscode.commands.executeCommand(buttons[0].command.command, ...buttons[0].command.arguments);
  await until('the viewer of the example', () =>
    vscode.window.tabGroups.all.some(g => g.tabs.some(t => t.label === 'EvenOnes')), 120);
  console.log('1-dfa.auto: viewer open');

  for (const prefix of ['dfa', 'nfa', 'regex', 'pda', 'tm', 'grammar', 'simp']) {
    const blank = await vscode.workspace.openTextDocument({ language: 'automata', content: '' });
    const editor = await vscode.window.showTextDocument(blank, vscode.ViewColumn.One);
    await vscode.commands.executeCommand('editor.action.insertSnippet', { langId: 'automata', name: snippets[prefix] });
    await until('the lens of the ' + prefix + ' snippet', async () => (await lenses(blank)).length > 0, 120);
    await new Promise(done => setTimeout(done, 1500));
    const wrong = vscode.languages.getDiagnostics(blank.uri);
    if (wrong.length > 0) {
      throw new Error('the ' + prefix + ' snippet has errors: ' + wrong.map(d => d.message).join(' | ') + '\n' + editor.document.getText());
    }
  }
  console.log('snippets: no errors');
};
