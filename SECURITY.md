# Security

`MarkdownRenderer` is made for text you don't control, such as the answer of a language model or a message from somebody else. Please report it if such a text can do more than it should, for example:

- crash an app, freeze it or use up its memory
- load an image from an address that the app doesn't allow
- open a link that nobody has chosen, or hide where it leads

## Report a vulnerability

Please don't open a public issue. Use [Report a vulnerability](https://github.com/alexanderwe/swift-markdown-renderer/security/advisories/new) instead, and add the Markdown source that causes the problem.

Only the latest version gets fixes.

## Protect your app

The guide about [untrusted text](Sources/Documentation.docc/Articles/ShowingUntrustedText.md) explains which protections are always on, and which decisions are up to your app.
