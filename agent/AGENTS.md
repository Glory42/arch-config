# Global agent rules

These apply in every repository, in every agent.

- Never add `Co-Authored-By` or `Claude-Session` trailers to commit messages.
- Never delete or overwrite a `.env` file. If a value must change, edit the file in place. If a command would remove `.env`, stop and ask.
- Prefer the repository's own documented commands and conventions over guessing.
