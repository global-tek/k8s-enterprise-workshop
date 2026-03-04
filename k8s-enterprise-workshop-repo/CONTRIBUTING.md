# Contributing to Enterprise Kubernetes Workshop

Thank you for your interest in contributing to the Enterprise Kubernetes Workshop! This document provides guidelines and instructions for contributing.

## Table of Contents

- [Code of Conduct](#code-of-conduct)
- [How Can I Contribute?](#how-can-i-contribute)
- [Development Setup](#development-setup)
- [Contribution Workflow](#contribution-workflow)
- [Style Guidelines](#style-guidelines)
- [Community](#community)

## Code of Conduct

This project adheres to a code of conduct. By participating, you are expected to uphold this code:

- Be respectful and inclusive
- Welcome newcomers and help them learn
- Focus on what is best for the community
- Show empathy towards other community members
- Accept constructive criticism gracefully

## How Can I Contribute?

### Reporting Bugs

Before creating bug reports, please check existing issues. When creating a bug report, include:

- **Clear title and description**
- **Steps to reproduce** the problem
- **Expected behavior**
- **Actual behavior**
- **Environment details** (OS, Kubernetes version, etc.)
- **Screenshots** if applicable
- **Logs** if relevant

Example bug report:

```markdown
**Lab**: Module 01, Lab 02 - Advanced Scheduling
**Environment**: macOS 13.0, Kind 0.20.0, Kubernetes 1.28

**Expected**: Pods should be distributed across nodes with anti-affinity
**Actual**: All pods scheduled on single node

**Steps to Reproduce**:
1. Create cluster with lab configuration
2. Deploy the anti-affinity example
3. Run `kubectl get pods -o wide`

**Logs**:
```
[paste relevant logs]
```
```

### Suggesting Enhancements

Enhancement suggestions are tracked as GitHub issues. When creating an enhancement suggestion:

- **Use a clear and descriptive title**
- **Provide detailed description** of the suggested enhancement
- **Explain why this enhancement would be useful**
- **List examples** of where this would help
- **Include mockups or examples** if applicable

### Contributing Content

We welcome contributions of:

#### New Labs
- Practical, hands-on exercises
- Clear learning objectives
- Step-by-step instructions
- Validation criteria
- Troubleshooting section

#### New Projects
- Real-world scenarios
- Integration of multiple concepts
- Comprehensive requirements
- Success criteria
- Extensions for advanced learners

#### Documentation Improvements
- Clarifications of existing content
- Additional examples
- Better diagrams or visualizations
- Corrections of errors
- Translation to other languages

#### Scripts and Automation
- Setup scripts
- Validation scripts
- Cleanup utilities
- CI/CD examples

## Development Setup

### Prerequisites

1. Fork the repository on GitHub
2. Clone your fork locally:
   ```bash
   git clone https://github.com/YOUR-USERNAME/k8s-enterprise-workshop.git
   cd k8s-enterprise-workshop
   ```

3. Add upstream remote:
   ```bash
   git remote add upstream https://github.com/ORIGINAL-OWNER/k8s-enterprise-workshop.git
   ```

4. Install prerequisites:
   ```bash
   ./scripts/install-prerequisites.sh
   ```

### Testing Your Changes

#### For Labs
1. **Test the entire lab** from scratch
2. Follow your own instructions exactly
3. Verify all commands work
4. Ensure cleanup works properly
5. Test on different OS if possible

#### For Scripts
1. Test on fresh environment
2. Handle errors gracefully
3. Provide clear output
4. Include dry-run mode where appropriate
5. Add usage documentation

#### For Documentation
1. Check for typos and grammar
2. Verify all links work
3. Ensure code examples are correct
4. Test examples if they're executable

## Contribution Workflow

### 1. Create a Branch

```bash
git checkout -b feature/descriptive-name
# or
git checkout -b fix/bug-description
```

Branch naming conventions:
- `feature/` - New features or content
- `fix/` - Bug fixes
- `docs/` - Documentation only changes
- `refactor/` - Code restructuring
- `test/` - Adding or updating tests

### 2. Make Your Changes

- Keep changes focused and atomic
- Write clear commit messages
- Test thoroughly
- Update documentation

### 3. Commit Your Changes

Follow conventional commit format:

```bash
git commit -m "type(scope): description

Detailed explanation of the change (if needed)

Fixes #123"
```

Types:
- `feat`: New feature or content
- `fix`: Bug fix
- `docs`: Documentation changes
- `style`: Formatting changes
- `refactor`: Code restructuring
- `test`: Adding tests
- `chore`: Maintenance tasks

Examples:
```bash
git commit -m "feat(lab): add advanced scheduling lab for module 01"
git commit -m "fix(script): handle missing kubectl in install script"
git commit -m "docs(readme): clarify prerequisites for Mac users"
```

### 4. Push and Create Pull Request

```bash
git push origin feature/descriptive-name
```

Then create a pull request on GitHub with:

- **Clear title** describing the change
- **Description** of what and why
- **Testing performed**
- **Screenshots** if applicable
- **Related issues** (e.g., "Fixes #123")

### Pull Request Template

```markdown
## What does this PR do?

Brief description of the changes.

## Why is this change needed?

Explain the motivation and context.

## How was this tested?

- [ ] Tested on Linux
- [ ] Tested on macOS
- [ ] Tested on Windows/WSL2
- [ ] Tested with Kubernetes 1.27+
- [ ] All validation steps passed

## Documentation

- [ ] Updated README if needed
- [ ] Updated module documentation
- [ ] Added comments to complex code
- [ ] Updated CHANGELOG

## Checklist

- [ ] Code follows style guidelines
- [ ] Self-review completed
- [ ] Changes generate no new warnings
- [ ] Tests added/updated as needed
- [ ] Documentation updated

## Related Issues

Fixes #(issue number)
```

## Style Guidelines

### Markdown Style

- Use heading hierarchy properly (# > ## > ###)
- Include blank lines around headings
- Use code blocks with language specifiers
- Keep line length reasonable (80-120 chars)
- Use tables for structured data
- Include alt text for images

Example:
````markdown
## Section Title

Brief introduction to the section.

### Subsection

Explanation with examples.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: example
```

**Key Points:**
- First point
- Second point
````

### Shell Script Style

- Use `#!/bin/bash` shebang
- Set error handling: `set -euo pipefail`
- Use meaningful variable names
- Add comments for complex logic
- Include usage/help function
- Provide clear error messages
- Use functions for reusability

Example:
```bash
#!/bin/bash

set -euo pipefail

# Configuration
readonly CLUSTER_NAME="${1:-enterprise}"
readonly NODE_COUNT="${2:-3}"

# Functions
usage() {
    cat <<EOF
Usage: $0 [CLUSTER_NAME] [NODE_COUNT]

Create a Kubernetes cluster.

Arguments:
    CLUSTER_NAME    Name of the cluster (default: enterprise)
    NODE_COUNT      Number of worker nodes (default: 3)
EOF
}

main() {
    log_info "Creating cluster ${CLUSTER_NAME} with ${NODE_COUNT} workers..."
    # Implementation
}

# Run
if [[ "${1:-}" == "-h" ]] || [[ "${1:-}" == "--help" ]]; then
    usage
    exit 0
fi

main "$@"
```

### YAML Style

- Use 2-space indentation
- Add comments for complex configurations
- Group related configuration together
- Use meaningful names
- Follow Kubernetes conventions

Example:
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: my-app
  labels:
    app: my-app
    environment: production
spec:
  # Security context for non-root execution
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
  
  containers:
  - name: app
    image: nginx:alpine
    
    # Resource limits to prevent resource exhaustion
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
      limits:
        cpu: 500m
        memory: 512Mi
```

### Documentation Style

- **Be clear and concise**
- **Use active voice**
- **Include examples**
- **Define acronyms on first use**
- **Structure logically**
- **Test all code examples**

## Review Process

1. **Automated checks** run on pull requests
2. **Maintainer review** for content and quality
3. **Testing** verification if applicable
4. **Feedback** provided for improvements
5. **Merge** once approved

### What Reviewers Look For

- **Correctness**: Does it work as described?
- **Clarity**: Is it easy to understand?
- **Completeness**: Are all necessary parts included?
- **Consistency**: Does it match existing style?
- **Value**: Does it improve the workshop?

## Community

### Getting Help

- **GitHub Issues**: For bugs and feature requests
- **Discussions**: For questions and general discussion
- **Discord/Slack**: For real-time chat (if available)

### Recognition

Contributors are recognized in:
- `CONTRIBUTORS.md` file
- Release notes
- Project documentation

## License

By contributing, you agree that your contributions will be licensed under the same license as the project (MIT License).

## Questions?

If you have questions about contributing, please:
1. Check existing documentation
2. Search closed issues
3. Ask in discussions
4. Open a new issue

---

**Thank you for contributing to the Enterprise Kubernetes Workshop!** 🎉

Your contributions help developers around the world learn Kubernetes and build better systems.
