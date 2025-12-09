# CLAUDE.md - AI Assistant Guidelines

This file provides guidance for AI assistants working with this codebase.

## Repository Overview

- **Repository**: sdancer/eg
- **Status**: New project (initial setup)

## Project Structure

```
/home/user/eg/
├── CLAUDE.md          # AI assistant guidelines (this file)
└── (project files to be added)
```

## Development Workflow

### Git Conventions

1. **Branch Naming**: Use descriptive branch names following the pattern:
   - `feature/<description>` for new features
   - `fix/<description>` for bug fixes
   - `refactor/<description>` for code refactoring
   - `claude/<session-id>` for AI-assisted development sessions

2. **Commit Messages**: Write clear, descriptive commit messages:
   - Use present tense ("Add feature" not "Added feature")
   - Keep the first line under 72 characters
   - Reference issues when applicable

3. **Pull Requests**: Include:
   - A summary of changes
   - Testing instructions
   - Any relevant context

### Code Style

- Follow language-specific best practices
- Keep code simple and readable
- Avoid over-engineering; only implement what's needed
- Add comments only where logic isn't self-evident

## Commands

### Common Development Commands

```bash
# Git operations
git status                    # Check current state
git add .                     # Stage all changes
git commit -m "message"       # Commit changes
git push -u origin <branch>   # Push to remote
```

## Guidelines for AI Assistants

### Before Making Changes

1. Read and understand existing code before modifying
2. Check for existing patterns and conventions in the codebase
3. Understand the purpose of the change being requested

### When Implementing Changes

1. Make minimal, focused changes that address the specific request
2. Don't add unnecessary features, refactoring, or "improvements"
3. Avoid introducing security vulnerabilities (SQL injection, XSS, etc.)
4. Test changes when possible before committing

### Code Quality

1. Keep solutions simple and maintainable
2. Follow existing code patterns in the repository
3. Don't over-abstract or create unnecessary utilities
4. Remove unused code completely; don't comment it out

### Documentation

1. Only create documentation when explicitly requested
2. Keep comments minimal and meaningful
3. Update this CLAUDE.md file as project conventions evolve

## Project-Specific Notes

*This section will be updated as the project develops with specific conventions, dependencies, and requirements.*

---

*Last updated: 2024-12-09*
