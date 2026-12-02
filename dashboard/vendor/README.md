# Vendored browser libraries

Served by `dashboard/server.py` so the dashboard never loads code from another host.

| File | Library | License | SHA-512 (matches the cdnjs SRI hash for this version) |
|---|---|---|---|
| `marked.min.js` | [marked](https://github.com/markedjs/marked) 12.0.2 | MIT | `sha512-xeUh+KxNyTufZOje++oQHstlMQ8/rpyzPuM+gjMFYK3z5ILJGE7l2NvYL+XfliKURMpBIKKp1XoPN/qswlSMFA==` |
| `purify.min.js` | [DOMPurify](https://github.com/cure53/DOMPurify) 3.1.6 | Apache-2.0 or MPL-2.0 | `sha512-jB0TkTBeQC9ZSkBqDhdmfTv1qdfbWpGE72yJ/01Srq6hEzZIz2xkz1e57p9ai7IeHMwEG7HpzG6NdptChif5Pg==` |

Check: `openssl dgst -sha512 -binary <file> | openssl base64 -A` and compare with
`https://api.cdnjs.com/libraries/<library>/<version>?fields=sri`. The license headers are kept inside the files.
