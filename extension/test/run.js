const path = require('path');
const { runTests } = require('@vscode/test-electron');

async function main() {
  const root = path.resolve(__dirname, '..');
  await runTests({
    version: process.env.VSCODE_VERSION || 'stable',
    extensionDevelopmentPath: process.env.EXTENSION_PATH ? path.resolve(process.env.EXTENSION_PATH) : root,
    extensionTestsPath: path.join(__dirname, 'suite.js'),
    launchArgs: [path.resolve(root, '..', 'test', 'files'), '--disable-extensions']
  });
}

main().catch(error => {
  console.error(error);
  process.exit(1);
});
