# Getting Started Guide

Welcome to the Enterprise Kubernetes Workshop! This guide will help you get started on your journey to becoming an enterprise Kubernetes expert.

## 🎯 Before You Begin

### Time Commitment
- **Full Workshop**: 15-16 weeks (10-15 hours/week)
- **Single Module**: 1-2 weeks (8-12 hours)
- **Individual Lab**: 1-3 hours
- **Module Project**: 4-8 hours

### Your Learning Style

**Are you a beginner to Kubernetes?**
- Start with Module 01 and progress sequentially
- Don't skip the fundamentals
- Complete all labs before projects
- Join the community for support

**Are you experienced with Kubernetes?**
- Review Module 01 quickly as a refresher
- Jump to modules that interest you
- Focus on advanced topics and projects
- Consider contributing improvements

**Are you preparing for certification?**
- This workshop covers CKA and CKAD content
- Module 03 helps with CKS preparation
- Practice labs extensively
- Review official exam curriculum alongside

## 📋 Prerequisites Checklist

Before starting, ensure you have:

- [ ] A development machine meeting minimum requirements
- [ ] Docker or Podman installed and running
- [ ] kubectl installed
- [ ] KinD installed
- [ ] Helm installed
- [ ] Git installed
- [ ] Basic understanding of:
  - [ ] Linux command line
  - [ ] Containers and Docker
  - [ ] YAML syntax
  - [ ] Basic networking concepts

## 🚀 Quick Start (30 minutes)

### Step 1: Clone the Repository

```bash
git clone <your-repo-url>
cd k8s-enterprise-workshop-repo
```

### Step 2: Install Prerequisites

```bash
# Run the installation script
chmod +x scripts/install-prerequisites.sh
./scripts/install-prerequisites.sh
```

This script will:
- Check your system
- Install kubectl, KinD, Helm
- Install additional tools (yq, jq, k9s)
- Verify installations

### Step 3: Create Your First Cluster

```bash
# Make the script executable
chmod +x scripts/01-foundation/create-kind-cluster.sh

# Create a standard cluster (recommended for most labs)
./scripts/01-foundation/create-kind-cluster.sh my-first-cluster standard
```

Wait 2-5 minutes for the cluster to be ready.

### Step 4: Verify Your Cluster

```bash
# Check cluster status
kubectl cluster-info

# View nodes
kubectl get nodes

# View system pods
kubectl get pods -n kube-system

# Test metrics
kubectl top nodes
```

If all commands succeed, you're ready! 🎉

### Step 5: Start Module 01

```bash
# Navigate to Module 01
cd modules/01-foundation

# Read the module overview
cat README.md

# Start Lab 01
cd ../../labs/01-foundation/lab-01-cluster-setup
cat README.md
```

## 📚 Recommended Learning Path

### Path 1: Complete Sequential (Recommended for Most)

**Weeks 1-2: Foundation**
- Read Module 01 documentation
- Complete all 5 labs
- Build Project 01 (Multi-Tenant Platform)

**Weeks 3-4: Networking**
- Read Module 02 documentation
- Complete all 5 labs
- Build Project 01 (Zero-Trust Network)

**Weeks 5-6: Security**
- Read Module 03 documentation
- Complete all 5 labs
- Build Project 01 (Secure Platform)

**Weeks 7-8: Observability**
- Read Module 04 documentation
- Complete all 5 labs
- Build Project 01 (Observability Platform)

**Weeks 9-10: Service Mesh**
- Read Module 05 documentation
- Complete all 5 labs
- Build Project 01 (Mesh Deployment)

**Weeks 11-12: GitOps**
- Read Module 06 documentation
- Complete all 5 labs
- Build Project 01 (GitOps Pipeline)

**Weeks 13-14: Disaster Recovery**
- Read Module 07 documentation
- Complete all 5 labs
- Build Project 01 (Backup System)

**Weeks 15-16: Advanced Topics**
- Read Module 08 documentation
- Complete all 5 labs
- Build Capstone Project

### Path 2: Focus on Specific Topics

**Security Focus** (4-6 weeks):
1. Module 01 (Foundation) - 2 weeks
2. Module 03 (Security) - 2 weeks
3. Module 05 (Service Mesh - Security) - 1 week
4. Security projects from each module - 1-2 weeks

**Platform Engineering Focus** (6-8 weeks):
1. Module 01 (Foundation) - 2 weeks
2. Module 02 (Networking) - 1 week
3. Module 04 (Observability) - 2 weeks
4. Module 06 (GitOps) - 1 week
5. Module 08 (Advanced Topics) - 2 weeks

**SRE Focus** (6-8 weeks):
1. Module 01 (Foundation) - 1 week
2. Module 04 (Observability) - 3 weeks
3. Module 06 (GitOps) - 2 weeks
4. Module 07 (Disaster Recovery) - 2 weeks

### Path 3: Quick Overview (1-2 weeks)

For experienced users wanting a quick overview:
- Skim all module READMEs
- Complete one lab from each module
- Build one project of your choice
- Focus on areas new to you

## 🎓 How to Use Each Module

### Step 1: Read the Module README
- Understand concepts
- Review architecture diagrams
- Study code examples
- Note best practices

### Step 2: Complete Labs in Order
- Follow step-by-step instructions
- Understand each command before running
- Verify results at each step
- Troubleshoot issues independently first
- Document your learnings

### Step 3: Build the Module Project
- Review project requirements
- Plan your implementation
- Build incrementally
- Test thoroughly
- Document your work

### Step 4: Review and Reflect
- What did you learn?
- What challenges did you face?
- How would you improve the design?
- What would you do differently in production?

## 💡 Tips for Success

### General Tips

1. **Don't Rush**: Understanding is more important than speed
2. **Practice Regularly**: Hands-on practice is crucial
3. **Document Everything**: Keep notes of what you learn
4. **Join the Community**: Ask questions, help others
5. **Break Down Problems**: Tackle issues step by step
6. **Read Error Messages**: They usually tell you what's wrong
7. **Use kubectl describe and logs**: Your debugging best friends

### Lab-Specific Tips

1. **Read Completely First**: Don't start typing before reading the full lab
2. **Verify Each Step**: Check results before proceeding
3. **Save Your Work**: Keep configuration files organized
4. **Clean Up**: Delete resources when done to free resources
5. **Screenshot Success**: Document working configurations
6. **Try Breaking Things**: Learn by fixing what you break

### Project Tips

1. **Plan Before Building**: Design your architecture first
2. **Start Simple**: Build core functionality first
3. **Test Continuously**: Validate as you build
4. **Version Control**: Use git for your project code
5. **Document Decisions**: Why did you choose this approach?
6. **Review Regularly**: Check against requirements

## 🔧 Development Environment Setup

### Recommended VS Code Extensions

```bash
# Install VS Code extensions
code --install-extension ms-kubernetes-tools.vscode-kubernetes-tools
code --install-extension redhat.vscode-yaml
code --install-extension ms-azuretools.vscode-docker
code --install-extension GitHub.copilot
```

### kubectl Aliases (Optional but Helpful)

Add to your `~/.bashrc` or `~/.zshrc`:

```bash
alias k='kubectl'
alias kgp='kubectl get pods'
alias kgs='kubectl get services'
alias kgn='kubectl get nodes'
alias kdesc='kubectl describe'
alias klogs='kubectl logs'
alias kexec='kubectl exec -it'
alias kctx='kubectl config use-context'
alias kns='kubectl config set-context --current --namespace'

# Completion
source <(kubectl completion bash)  # or zsh
```

### Helpful Tools

```bash
# k9s - Terminal UI for Kubernetes
brew install k9s  # or see installation script

# kubectx/kubens - Context and namespace switching
brew install kubectx

# stern - Multi-pod log tailing
brew install stern

# helm-docs - Generate Helm chart documentation
brew install norwoodj/tap/helm-docs
```

## 📊 Track Your Progress

Create a progress tracking file:

```bash
cp docs/PROGRESS_TEMPLATE.md MY_PROGRESS.md
```

Update it as you complete each module:

```markdown
# My Workshop Progress

## Module 01: Foundation
- [x] Read module documentation
- [x] Lab 01: HA Cluster Setup
- [x] Lab 02: Advanced Scheduling
- [ ] Lab 03: Storage Configuration
- [ ] Lab 04: Resource Management
- [ ] Lab 05: RBAC Configuration
- [ ] Project 01: Multi-Tenant Cluster

## Module 02: Networking
- [ ] Read module documentation
...
```

## 🆘 Getting Help

### When You're Stuck

1. **Check the troubleshooting guide**: [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)
2. **Review module documentation**: Often has answers
3. **Read error messages carefully**: They're usually helpful
4. **Search existing issues**: Someone may have faced this before
5. **Ask in discussions**: Community is here to help
6. **Open an issue**: Provide details for better help

### Providing Good Questions

When asking for help, include:
- What you're trying to do
- What you expected to happen
- What actually happened
- Steps to reproduce
- Error messages (full text)
- Environment details (OS, versions)
- What you've already tried

## 🎖️ Completion Certificate

Upon completing all modules and the capstone project:

1. Document your journey
2. Share your projects (if comfortable)
3. Contribute improvements back
4. Help others in the community
5. Consider taking official certifications (CKA, CKAD, CKS)

## 📅 Sample 16-Week Schedule

| Week | Module | Focus | Hours |
|------|--------|-------|-------|
| 1 | 01 | Foundation concepts, Labs 1-3 | 10-12 |
| 2 | 01 | Labs 4-5, Project 1 | 10-12 |
| 3 | 02 | Networking concepts, Labs 1-3 | 10-12 |
| 4 | 02 | Labs 4-5, Project 1 | 10-12 |
| 5 | 03 | Security concepts, Labs 1-3 | 10-12 |
| 6 | 03 | Labs 4-5, Project 1 | 10-12 |
| 7 | 04 | Observability concepts, Labs 1-3 | 10-12 |
| 8 | 04 | Labs 4-5, Project 1 | 10-12 |
| 9 | 05 | Service Mesh concepts, Labs 1-3 | 10-12 |
| 10 | 05 | Labs 4-5, Project 1 | 10-12 |
| 11 | 06 | GitOps concepts, Labs 1-3 | 10-12 |
| 12 | 06 | Labs 4-5, Project 1 | 10-12 |
| 13 | 07 | DR concepts, Labs 1-3 | 10-12 |
| 14 | 07 | Labs 4-5, Project 1 | 10-12 |
| 15 | 08 | Advanced concepts, Labs 1-3 | 10-12 |
| 16 | 08 | Labs 4-5, Capstone Project | 10-12 |

## 🚀 Ready to Start?

Now that you're set up, let's begin your journey:

```bash
cd modules/01-foundation
cat README.md
```

**Welcome to the Enterprise Kubernetes Workshop! Let's build something amazing together! 🎉**

---

**Questions?** Check the [FAQ](docs/FAQ.md) or open a discussion!

**Found an issue?** Please report it so we can improve the workshop for everyone!

**Want to contribute?** See our [Contributing Guide](CONTRIBUTING.md)!
