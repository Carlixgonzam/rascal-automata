import { readdir, readFile } from 'fs/promises';
import * as path from 'path';
import * as vscode from 'vscode';
import { LanguageParameter, ParameterizedLanguageServer, VSCodeUriResolverServer } from '@usethesource/rascal-vscode-dsl-lsp-server';

function loc(file: string, inside?: string): string {
    const uri = vscode.Uri.file(file).toString();
    return inside === undefined ? '|' + uri + '|' : '|' + uri.replace('file://', 'jar+file://') + '!/' + inside + '|';
}

function names(text: string): string[] {
    return [...text.matchAll(/^(?:(?:dfa|nfa|regex|pda|tm|grammar|simp) +)?(\w+)(?= *$| *=| +over\b)/gm)].map(m => m[1]);
}

async function openExample(folder: string, name?: string) {
    const files = (await readdir(folder)).filter(f => f.endsWith('.auto')).sort();
    const examples = await Promise.all(files.map(async file => {
        const text = await readFile(path.join(folder, file), 'utf8');
        return { label: file, description: names(text).join(', '), text };
    }));
    const chosen = name === undefined
        ? await vscode.window.showQuickPick(examples, { placeHolder: 'Choose an example; it opens as a new file that you can edit and save' })
        : examples.find(e => e.label === name);
    if (!chosen) {
        return;
    }
    const document = await vscode.workspace.openTextDocument({ language: 'automata', content: chosen.text });
    return vscode.window.showTextDocument(document);
}

export function activate(context: vscode.ExtensionContext) {
    const examples = context.asAbsolutePath(path.join('dist', 'examples'));
    context.subscriptions.push(vscode.commands.registerCommand('automata.openExample', (name?: string) => openExample(examples, name)));
    const jars = context.asAbsolutePath(path.join('dist', 'rascal-lsp'));
    const automata = context.asAbsolutePath(path.join('assets', 'jars', 'automata.jar'));
    const rascal = path.join(jars, 'rascal.jar');
    const lsp = path.join(jars, 'rascal-lsp.jar');
    const language: LanguageParameter = {
        pathConfig: 'pathConfig(srcs=[' + [loc(automata, ''), loc(lsp, 'library'), '|std:///|'].join(', ') + '], '
            + 'libs=[' + [loc(rascal), loc(lsp)].join(', ') + '])',
        name: 'Automata',
        extensions: ['auto'],
        mainModule: 'lang::automata::Ide',
        mainFunction: 'contributions'
    };
    const logger = vscode.window.createOutputChannel('Automata', { log: true });
    const files = new VSCodeUriResolverServer(false, logger);
    const server = new ParameterizedLanguageServer(context, files, jars, true, 'automata', 'Automata', language);
    context.subscriptions.push(server, logger);
}

export function deactivate() {
}
