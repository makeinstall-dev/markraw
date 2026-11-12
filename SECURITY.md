# Security

## Reporting a vulnerability

Please report security problems privately, not in a public issue: on the repository's **Security** tab, choose **Report a vulnerability**. GitHub keeps the report visible only to you and the maintainer until a fix is released.

Include the Markraw and macOS versions, what an attacker can do, and the steps or a file that shows it. You should get a reply within a week.

Only the latest release gets security fixes.

## What's in scope

Markraw opens Markdown files you may not have written: a README in a cloned repository, a file someone sent you. Problems where such a file can do more than show text and images are in scope, for example:

- a document that runs script in the preview, the Finder preview (QuickLook), an exported HTML file or an exported PDF;
- a document that reads files outside the folders you opened, or loads anything over the network from the Finder preview;
- the `markraw` command installer running something other than the install or uninstall it asks your password for.

How the app is designed to prevent these is recorded in the decision records: [0002](docs/decisions/0002-the-app-is-unsandboxed-quicklook-is-sandboxed-and-offline.md) (the app isn't sandboxed, the Finder preview is), [0003](docs/decisions/0003-previews-are-served-from-memory-never-written-to-disk.md) (previews are never written to disk), [0004](docs/decisions/0004-the-readable-root-is-limited-to-the-folders-the-user-opened.md) (which files a preview can read) and [0006](docs/decisions/0006-csp-inline-scripts-and-the-assets-host-never-unsafe-eval.md) (which scripts a page can run).

Out of scope:

- bugs in macOS, WebKit or Quick Look themselves (report them to Apple);
- the app having the same access to your files as any app you run, since it isn't sandboxed ([0002](docs/decisions/0002-the-app-is-unsandboxed-quicklook-is-sandboxed-and-offline.md));
- someone who already has access to your Mac account;
- the website, unless a page there runs script it shouldn't.
