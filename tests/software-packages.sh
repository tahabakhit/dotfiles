#!/bin/sh
# Render and exercise the native package paths without installing anything.
set -eu
repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
# shellcheck source=helpers/chezmoi-fixture.sh
. "$repo/tests/helpers/chezmoi-fixture.sh"
fixture_init
cp -R "$repo/.chezmoiscripts" "$fixture_source/"
fixture_path=$tmp/bin
mkdir "$fixture_path" "$tmp/alternate" "$tmp/builds"
for tool in chezmoi cat awk grep mkdir mktemp mv rm sed; do
    ln -s "$(command -v "$tool")" "$fixture_path/$tool"
done

hook=$fixture_source/.chezmoiscripts/run_onchange_before_10-install-packages.sh.tmpl
render() { cm execute-template --file "$hook" "$@" > "$tmp/hook"; }
run_hook() {
    env -i PATH="$fixture_path" HOME="$tmp/home" TMPDIR="$tmp/builds" FIXTURE_UID="$1" \
        FIXTURE_AVAILABLE="$2" FIXTURE_INSTALLED="${3:-}" \
        FIXTURE_INSTALL_STATUS="${4:-0}" FIXTURE_QUERY_STATUS="${5:-0}" \
        FIXTURE_BUILD_STATUS="${6:-0}" FIXTURE_READ_PROMPTS="${7:-0}" \
        FIXTURE_REX_SOURCE="${fixture_rex_source:-superlogical}" \
        FIXTURE_DNF_STYLE="${fixture_dnf_style:-5}" \
        /bin/sh "$tmp/hook" > "$tmp/actual" 2> "$tmp/messages"
}
mock() {
    {
        printf '%s\n' '#!/bin/sh'
        cat
    } > "$fixture_path/$1"
    chmod +x "$fixture_path/$1"
}
mock id << 'SCRIPT'
printf '%s\n' "$FIXTURE_UID"
SCRIPT
mock sudo << 'SCRIPT'
printf '%s\n' sudo
exec "$@"
SCRIPT
mock mise << 'SCRIPT'
printf '%s\n' 'The package hook must not invoke mise.' >&2
exit 99
SCRIPT
mock pacman << 'SCRIPT'
case $1 in
    -Q)
        test "$2 $3" = '-- base-devel'
        case " $FIXTURE_INSTALLED " in *' base-devel '*) exit 0 ;; *) exit 1 ;; esac
        ;;
    -T)
        shift 2
        status=0
        for package do
            case " $FIXTURE_INSTALLED " in
                *" $package "*) ;;
                *) printf '%s\n' "$package"; status=127 ;;
            esac
        done
        exit "$status"
        ;;
    -Sl)
        [ "$FIXTURE_QUERY_STATUS" -eq 0 ] || exit "$FIXTURE_QUERY_STATUS"
        for package in $FIXTURE_AVAILABLE; do
            if [ "$package" = rex ] && [ "$FIXTURE_REX_SOURCE" = superlogical ]; then
                printf 'rex %s 1.0-1\n' "$package"
            else
                printf 'extra %s 1.0-1\n' "$package"
            fi
        done
        exit 0
        ;;
esac
if [ "$FIXTURE_READ_PROMPTS" -eq 1 ] && [ "$*" = '-S --needed python-condense-json' ]; then
    IFS= read -r confirmation && [ "$confirmation" = y ] || exit 96
    printf '%s\n' 'Native dependency confirmation received'
fi
printf '%s\n' pacman "$@"
exit "$FIXTURE_INSTALL_STATUS"
SCRIPT
mock git << 'SCRIPT'
case $1 in
    init) ;;
    fetch)
        test "$6" = "https://aur.archlinux.org/${PWD##*/}.git" || exit 97
        printf '%s\n' "$7" > pinned-commit
        ;;
    rev-parse) cat pinned-commit ;;
    -c) printf '%s\n' 'sha256sums=("SKIP")' > PKGBUILD ;;
    *) exit 97 ;;
esac
SCRIPT
mock paru << 'SCRIPT'
test "$*" = '-Bi .' || exit 97
test -s PKGBUILD || exit 97
if [ "$FIXTURE_READ_PROMPTS" -eq 1 ] && [ "${PWD##*/}" = python-click-default-group ]; then
    IFS= read -r confirmation && [ "$confirmation" = y ] || exit 96
    printf '%s\n' 'Build dependency confirmation received'
fi
if [ "${PWD##*/}" = python-sqlite-fts4 ]; then
    grep -q '6d2d227665e609cdb00e78323a4cd8c778143e07e8dc98453b8edd0a2e3c8ad8' PKGBUILD || exit 97
fi
printf 'paru %s\n' "${PWD##*/}"
exit "$FIXTURE_BUILD_STATUS"
SCRIPT
mock dpkg-query << 'SCRIPT'
if [ "$*" = '-L rex' ]; then
    if [ "$FIXTURE_REX_SOURCE" = superlogical ]; then
        printf '%s\n' /usr/bin/rex /usr/lib/systemd/system/rex-login-server.service
    else
        printf '%s\n' /usr/bin/rex /usr/share/perl5/Rex.pm
    fi
    exit 0
fi
for package in $FIXTURE_INSTALLED; do
    printf 'installed %s\n' "$package"
done
printf '%s\n' 'config-files cass'
SCRIPT
mock rpm << 'SCRIPT'
if [ "$*" = '--eval %{_arch}' ]; then
    printf 'x86_64\n'
    exit 0
fi
for package in $FIXTURE_INSTALLED; do
    printf '%s\n' "$package"
done
SCRIPT
mock apt-cache << 'SCRIPT'
[ "$FIXTURE_QUERY_STATUS" -eq 0 ] || exit "$FIXTURE_QUERY_STATUS"
if [ "$*" = 'madison rex' ]; then
    if [ "$FIXTURE_REX_SOURCE" = superlogical ]; then
        printf '%s\n' ' rex | 1.0-1 | https://pkgs.superlogical.com/rex/apt preview/main amd64 Packages'
    else
        printf '%s\n' ' rex | 1.0-1 | https://deb.debian.org/debian main amd64 Packages' \
            ' rex | 0.9-1 | https://pkgs.superlogical.com/rex/apt preview/main amd64 Packages'
    fi
    exit 0
fi
test "$1 $2" = 'policy --' || exit 98
shift 2
for package do
    printf '%s:\n' "$package"
    case " $FIXTURE_AVAILABLE " in
        *" $package "*) printf '%s\n' '  Candidate: 1.0-1' ;;
        *) printf '%s\n' '  Candidate: (none)' ;;
    esac
done
SCRIPT
mock apt-get << 'SCRIPT'
printf '%s\n' apt-get "$@"
exit "$FIXTURE_INSTALL_STATUS"
SCRIPT
mock dnf << 'SCRIPT'
if [ "$1" = --quiet ]; then
    [ "$FIXTURE_QUERY_STATUS" -eq 0 ] || exit "$FIXTURE_QUERY_STATUS"
    test "$2 $3" = 'repoquery --available' || exit 98
    shift 3
    if [ "$1" = --repo=rex ]; then
        test "$*" = '--repo=rex --arch=x86_64 --latest-limit=1 --queryformat %{name}-%{evr}.%{arch}\n -- rex' || exit 98
        # The vendor also offers 1.0 and a newer release for aarch64.
        printf 'rex-2.0-1.x86_64\n'
    else
        test "$1 $3" = '--queryformat --' || exit 98
        case $2 in
            '%{name} %{repoid}\n') separator='\n' ;;
            '%{name} %{repoid}') separator='' ;;
            *) exit 98 ;;
        esac
        if [ "$FIXTURE_DNF_STYLE" -eq 4 ]; then separator="$separator\n"; fi
        for package in $FIXTURE_AVAILABLE; do
            if [ "$package" = rex ] && [ "$FIXTURE_REX_SOURCE" = superlogical ]; then
                printf '%s rex%b' "$package" "$separator"
            else
                printf '%s fedora%b' "$package" "$separator"
            fi
        done
    fi
else
    printf '%s\n' dnf "$@"
    exit "$FIXTURE_INSTALL_STATUS"
fi
SCRIPT

for manager in pacman apt-get dnf; do
    case $manager in
        pacman) family=arch; manifest=arch; rex_target=rex/rex; set -- -S --needed ;;
        apt-get) family=debian; manifest=apt; rex_target=rex=1.0-1; set -- install --no-upgrade ;;
        dnf) family=fedora; manifest=dnf; rex_target=rex-2.0-1.x86_64; set -- install ;;
    esac
    linux_data='{"chezmoi":{"os":"linux","arch":"amd64","osRelease":{"id":"fixture","idLike":"'$family' linux"}}}'
    data=$linux_data
    render
    if [ "$manager" = dnf ] && [ -e /run/ostree-booted ]; then
        test ! -s "$tmp/hook"
        continue
    fi
    sh -n "$tmp/hook"
    cm diff --include=scripts > "$tmp/diff"
    grep -Fq '10-install-packages.sh' "$tmp/diff"
    cat "$repo/packages/linux.txt" "$repo/packages/linux-$manifest.txt" > "$tmp/packages"
    available=$(paste -sd ' ' "$tmp/packages")
    {
        printf '%s\n' sudo "$manager" "$@"
        sed "s|^rex$|$rex_target|" "$tmp/packages"
    } > "$tmp/expected"
    run_hook 1000 "$available"
    diff -u "$tmp/expected" "$tmp/actual"
    test ! -s "$tmp/messages"
    if [ "$manager" = dnf ]; then
        (fixture_dnf_style=4; run_hook 1000 "$available")
        diff -u "$tmp/expected" "$tmp/actual"
        test ! -s "$tmp/messages"
    fi

    # A same-named package from another repository is not the requested Rex.
    except_rex=$(sed '/^rex$/d' "$tmp/packages" | paste -sd ' ' -)
    (fixture_rex_source=distro; run_hook 1000 'rex' "$except_rex")
    test ! -s "$tmp/actual"
    grep -Fxq "Packages unavailable from enabled $manager repositories: rex" "$tmp/messages"
    if [ "$manager" = apt-get ]; then
        (fixture_rex_source=distro; run_hook 1000 '' "$available" 0 6)
        test ! -s "$tmp/actual"
        grep -Fq 'Keeping it and skipping Superlogical Rex' "$tmp/messages"
    fi
    if [ "$manager" = dnf ]; then
        run_hook 1000 'rex' "$except_rex Rex"
        test ! -s "$tmp/actual"
        grep -Fxq 'Packages unavailable from enabled dnf repositories: rex' "$tmp/messages"
    fi

    # An already-installed package can be absent from the catalogs.
    partial_list=$(sed '/^htop$/d; /^fzf$/d; /^ghostty$/d' "$tmp/packages" | paste -sd ' ' -)
    run_hook 1000 "$partial_list" 'fzf ghostty'
    sed '/^htop$/d; /^fzf$/d; /^ghostty$/d' "$tmp/expected" | diff -u - "$tmp/actual"
    grep -Fxq "Packages unavailable from enabled $manager repositories: htop" "$tmp/messages"

    run_hook 1000 '' "$available" 0 6
    test ! -s "$tmp/actual" && test ! -s "$tmp/messages"
    run_hook 1000 '' "$(sed '/^htop$/d' "$tmp/packages" | paste -sd ' ' -)"
    test ! -s "$tmp/actual"
    grep -Fq 'Packages unavailable' "$tmp/messages"
    result=0
    run_hook 0 "$available" '' 7 || result=$?
    test "$result" -eq 7
    sed '1d' "$tmp/expected" | diff -u - "$tmp/actual"
    result=0
    run_hook 0 "$available" '' 0 6 || result=$?
    test "$result" -eq 6 && test ! -s "$tmp/actual"

    data=$(printf '%s' "$linux_data" | jq '. + {softwareSetup:false}')
    render
    test ! -s "$tmp/hook"
    data=$linux_data
    render --destination "$tmp/alternate"
    test ! -s "$tmp/hook"
done

data='{"chezmoi":{"os":"linux","arch":"amd64","osRelease":{"id":"arch","idLike":""}}}'
render
cat "$repo/packages/linux.txt" "$repo/packages/linux-arch.txt" > "$tmp/packages"
arch_native=$(sed '/^adrs$/d; /^cass$/d; /^promptfoo$/d; /^repomix$/d; /^python-llm$/d' "$tmp/packages" | paste -sd ' ' -)
run_hook 1000 "$arch_native base-devel" "$arch_native"
test ! -s "$tmp/messages"
test "$(sed -n '1,4p' "$tmp/actual" | paste -sd ' ' -)" = 'sudo pacman -S --needed'
grep -Fxq base-devel "$tmp/actual"
sed -n 's/^paru //p' "$tmp/actual" > "$tmp/build-order"
cat << 'BUILDS' | diff -u - "$tmp/build-order"
adrs
cass
python-click-default-group
python-condense-json
python-sqlite-fts4
sqlite-utils
python-llm
promptfoo
repomix
BUILDS

run_hook 1000 "$arch_native python-condense-json" "$arch_native base-devel python-click-default-group"
if grep -Eq '^(paru python-(condense-json|click-default-group)|base-devel)$' "$tmp/actual"; then exit 1; fi
grep -Fxq python-condense-json "$tmp/actual"

# Both a build and a native dependency install must read from the caller's stdin.
printf '%s\n' y y > "$tmp/confirmations"
run_hook 1000 "$arch_native python-condense-json" "$arch_native base-devel" 0 0 0 1 < "$tmp/confirmations"
grep -Fxq 'Build dependency confirmation received' "$tmp/actual"
grep -Fxq 'Native dependency confirmation received' "$tmp/actual"
grep -Fxq 'paru repomix' "$tmp/actual"

result=0
run_hook 0 "$arch_native" "$arch_native base-devel" || result=$?
test "$result" -eq 1 && test ! -s "$tmp/actual"
grep -Fq 'regular user' "$tmp/messages"
result=0
run_hook 1000 "$arch_native" "$arch_native base-devel" 0 0 8 || result=$?
test "$result" -eq 8 && test "$(grep -c '^paru ' "$tmp/actual")" -eq 1
test -z "$(ls -A "$tmp/builds")"

data='{"chezmoi":{"os":"linux","arch":"arm64","osRelease":{"id":"arch","idLike":""}}}'
render
run_hook 1000 "$arch_native" "$arch_native base-devel"
grep -Fxq 'Packages unavailable from enabled pacman repositories: promptfoo python-llm' "$tmp/messages"
sed -n 's/^paru //p' "$tmp/actual" > "$tmp/build-order"
printf '%s\n' adrs cass repomix | diff -u - "$tmp/build-order"

data='{"chezmoi":{"os":"linux","arch":"amd64","osRelease":{"id":"alpine","idLike":""}}}'
render
test ! -s "$tmp/hook"
data='{"chezmoi":{"os":"windows","arch":"amd64"}}'
render
test ! -s "$tmp/hook"

mock brew << 'SCRIPT'
printf '%s\n' "$@"
cat
SCRIPT
for arch in arm64 amd64; do
    data='{"chezmoi":{"os":"darwin","arch":"'$arch'"}}'
    render
    sh -n "$tmp/hook"
    {
        printf '%s\n' bundle install --no-upgrade --file=-
        cat "$repo/packages/Brewfile"
        if [ "$arch" = arm64 ]; then
            printf '%s\n' 'tap "dicklesworthstone/tap", trusted: { formulae: ["cass"] }' 'brew "dicklesworthstone/tap/cass"'
        fi
    } > "$tmp/expected"
    run_hook 1000 ''
    diff -u "$tmp/expected" "$tmp/actual"
    if [ "$arch" = amd64 ]; then
        grep -Fxq 'No Homebrew cass package is available for Intel macOS.' "$tmp/messages"
    else
        test ! -s "$tmp/messages"
    fi
done

# Check chezmoi's persistent hook state in the disposable fixture.
# Scope to the package hook: other scripts would change the real host.
hook_target=$tmp/home/.chezmoiscripts/10-install-packages.sh
mock brew << 'SCRIPT'
printf '%s\n' invoked >> "$HOME/brew-invocations"
cat > "$HOME/brew-manifest"
SCRIPT
data='{"chezmoi":{"os":"darwin","arch":"arm64"}}'
cm apply --include=scripts -- "$hook_target"
cm diff --include=scripts -- "$hook_target" > "$tmp/diff"
test ! -s "$tmp/diff"
cm apply --include=scripts -- "$hook_target"
test "$(wc -l < "$tmp/home/brew-invocations" | tr -d ' ')" -eq 1

printf '%s\n' 'brew "example-test-package"' >> "$fixture_source/packages/Brewfile"
cm diff --include=scripts -- "$hook_target" > "$tmp/diff"
grep -Fq 'brew "example-test-package"' "$tmp/diff"
cm apply --include=scripts -- "$hook_target"
test "$(wc -l < "$tmp/home/brew-invocations" | tr -d ' ')" -eq 2
grep -Fxq 'brew "example-test-package"' "$tmp/home/brew-manifest"
test ! -e "$tmp/home/.zshrc"
cm apply --persistent-state "$tmp/repair-state" --source-path -- "$hook"
test "$(wc -l < "$tmp/home/brew-invocations" | tr -d ' ')" -eq 3
printf 'package hook: ok\n'
