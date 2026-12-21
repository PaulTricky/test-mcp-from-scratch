#!/bin/bash
# Smart Git Commit Script for git-pushing skill
# Handles staging, commit message generation, and pushing

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored messages
info() { echo -e "${GREEN}→${NC} $1"; }
warn() { echo -e "${YELLOW}⚠${NC} $1"; }
error() { echo -e "${RED}✗${NC} $1" >&2; }

# Get current branch
CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD)
info "Current branch: $CURRENT_BRANCH"

# Check if there are changes
if git diff --quiet && git diff --cached --quiet; then
    warn "No changes to commit"
    exit 0
fi

# Stage all changes
info "Staging all changes..."
git add .

# Get staged files for commit message analysis
STAGED_FILES=$(git diff --cached --name-only)
DIFF_STAT=$(git diff --cached --stat)

# Analyze changes to determine commit type
determine_commit_type() {
    local files="$1"

    # Check for specific patterns
    if echo "$files" | grep -q "test"; then
        echo "test"
    elif echo "$files" | grep -qE "\.(md|txt|rst)$"; then
        echo "docs"
    elif echo "$files" | grep -qE "package\.json|requirements\.txt|Cargo\.toml"; then
        echo "chore"
    elif git diff --cached | grep -qE "^[\+].*fix|^[\+].*bug"; then
        echo "fix"
    elif git diff --cached | grep -qE "^[\+].*refactor"; then
        echo "refactor"
    else
        echo "feat"
    fi
}

# Analyze files to determine scope
determine_scope() {
    local files="$1"

    # Extract directory or component name
    local scope=$(echo "$files" | head -1 | cut -d'/' -f1)

    # Check for common patterns
    if echo "$files" | grep -q "plugin"; then
        echo "plugin"
    elif echo "$files" | grep -q "skill"; then
        echo "skill"
    elif echo "$files" | grep -q "agent"; then
        echo "agent"
    elif [ -n "$scope" ] && [ "$scope" != "." ]; then
        echo "$scope"
    else
        echo ""
    fi
}

# Fallback: build a message from file-name heuristics
heuristic_commit_msg() {
    local commit_type scope num_files description
    commit_type=$(determine_commit_type "$STAGED_FILES")
    scope=$(determine_scope "$STAGED_FILES")
    num_files=$(echo "$STAGED_FILES" | wc -l | xargs)

    if [ "$commit_type" = "docs" ]; then
        description="update documentation"
    elif [ "$commit_type" = "test" ]; then
        description="update tests"
    elif [ "$commit_type" = "chore" ]; then
        description="update dependencies"
    else
        description="update $num_files file(s)"
    fi

    if [ -n "$scope" ]; then
        echo "${commit_type}(${scope}): ${description}"
    else
        echo "${commit_type}: ${description}"
    fi
}

# Ask the Claude Code CLI to write a conventional commit message from the staged diff.
# Model can be overridden with CLAUDE_COMMIT_MODEL (default: haiku).
# Diff is capped (CLAUDE_COMMIT_MAX_DIFF bytes, default 60000) to keep the prompt small.
claude_commit_msg() {
    command -v claude >/dev/null 2>&1 || return 1

    local model="${CLAUDE_COMMIT_MODEL:-haiku}"
    local max_diff="${CLAUDE_COMMIT_MAX_DIFF:-60000}"
    local prompt="Write a git commit message for the staged changes below.
Rules:
- Conventional Commits: type(scope): subject  (types: feat, fix, docs, style, refactor, perf, test, build, ci, chore, revert)
- Subject in imperative mood, lowercase, no trailing period, max 72 characters
- If the change needs explaining, add a blank line and a short body (wrap at 72 chars); otherwise subject only
- Output ONLY the commit message: no code fences, quotes, preamble or footer"

    local msg
    msg=$(
        {
            echo "## Branch: $CURRENT_BRANCH"
            echo "## Files (status):"
            git diff --cached --name-status
            echo
            echo "## Stat:"
            git diff --cached --stat
            echo
            echo "## Diff (may be truncated):"
            git diff --cached | head -c "$max_diff"
        } | claude -p "$prompt" \
            --model "$model" \
            --tools "" \
            --no-session-persistence \
            --output-format text 2>/dev/null
    ) || return 1

    # Strip stray code fences and leading/trailing blank lines
    msg=$(printf '%s\n' "$msg" | sed '/^```/d' | sed -e '/./,$!d' | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}')
    [ -n "$msg" ] || return 1
    printf '%s' "$msg"
}

# Generate commit message if not provided
if [ -z "$1" ]; then
    info "Asking Claude Code to write the commit message..."
    if COMMIT_MSG=$(claude_commit_msg); then
        info "Claude generated commit message:"
        echo "$COMMIT_MSG" | sed 's/^/    /'
    else
        warn "Claude CLI unavailable or failed; using heuristic message"
        COMMIT_MSG=$(heuristic_commit_msg)
        info "Generated commit message: $COMMIT_MSG"
    fi
else
    COMMIT_MSG="$1"
    info "Using provided message: $COMMIT_MSG"
fi

# Create commit with Claude Code footer
git commit -m "$(cat <<EOF
${COMMIT_MSG}

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>
EOF
)"

COMMIT_HASH=$(git rev-parse --short HEAD)
info "Created commit: $COMMIT_HASH"

# Push to remote
info "Pushing to origin/$CURRENT_BRANCH..."

# Check if branch exists on remote
if git ls-remote --exit-code --heads origin "$CURRENT_BRANCH" >/dev/null 2>&1; then
    # Branch exists, just push
    if git push; then
        info "Successfully pushed to origin/$CURRENT_BRANCH"
        echo "$DIFF_STAT"
    else
        error "Push failed"
        exit 1
    fi
else
    # New branch, push with -u
    if git push -u origin "$CURRENT_BRANCH"; then
        info "Successfully pushed new branch to origin/$CURRENT_BRANCH"
        echo "$DIFF_STAT"

        # Check if it's GitHub and show PR link
        REMOTE_URL=$(git remote get-url origin)
        if echo "$REMOTE_URL" | grep -q "github.com"; then
            REPO=$(echo "$REMOTE_URL" | sed -E 's/.*github\.com[:/](.*)\.git/\1/')
            warn "Create PR: https://github.com/$REPO/pull/new/$CURRENT_BRANCH"
        fi
    else
        error "Push failed"
        exit 1
    fi
fi

exit 0