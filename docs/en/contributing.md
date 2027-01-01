# Contributing to Clover GNU/Linux

**English** | [Português](../contribuindo.md)

Thank you for helping Clover. This guide shows where things live, how to test changes and how to release them safely.

By participating, follow the [Code of Conduct](code-of-conduct.md) and see the
[Clover Manifesto](manifesto-clover.md) for the project's principles.

## Repository map

| Path | What lives here |
|---|---|
| `packaging/` | Sources of every local `.deb` package (`DEBIAN/` + files). Edit tools here. |
| `config/` | Parent package lists, Devuan sources, apt preferences and edition definitions (`config/editions/`). |
| `assets/` | Source app icons and original wallpaper artwork. |
| `scripts/` | ISO build, package builder, repository builder, verification and release scripts. |
| `upstream/` | `rebuild.conf` and patches for upstream packages built as `<version>+cloverN`. |
| `site/` | Source of the official website (published to `clover-devel/site`). `site/index.html` is pt-BR, `site/en/index.html` is English. |
| `docs/` | Documentation in Portuguese; `docs/en/` has the English translation. |
| `repo/` | Public archive keyring and `clover.list`. |
| `.github/workflows/` | CI: ISO builds, APT repository and site publishing. |
| `org-profile/` | Source of the `clover-devel` organization profile. |

## Where to change what

- **Tool behavior or UI text:** `packaging/clover-magic/usr/local/bin/` (`central-clover` is Sucuri; `clover_i18n.py` has pt-BR strings; `clover_ui.py` is shared UI).
- **Default theme, skeleton files, wallpapers:** `packaging/clover-base-config/`.
- The official editions are Desktop and Summit, defined in `config/editions/`; do not add image layers for discontinued editions.
- **Calamares installer:** `packaging/clover-calamares/`.
- **Package lists per edition:** `config/packages.list` (Desktop), `config/packages-summit.list` and `config/editions/{desktop,summit}.env`.
- **Website copy:** both `site/index.html` and `site/en/index.html` (keep both languages in sync).
- **Documentation:** Portuguese file in `docs/` and English mirror in `docs/en/` (keep both in sync).

## Local checks

```bash
bash scripts/check-release.sh          # version consistency across packages, site and docs
bash scripts/verify-repo.sh --no-iso   # lint, packaging, policies, dry-runs and site checks
python3 -m py_compile <changed-python-script>
bash -n <changed-shell-script>
```

Remove any `__pycache__` created by tests before committing. `verify-repo.sh` rejects loose images at the repository root: source files belong in `assets/`, installed copies in `packaging/`.

## Building packages and testing

```bash
bash scripts/make-local-pkgs.sh /tmp/clover-pkgs
ls /tmp/clover-pkgs
# inspect a package:
dpkg-deb -c /tmp/clover-pkgs/clover-magic_*.deb
# test installing on a disposable system or build the ISO:
sudo make build
make verify
```

To test a single binary without installing, run it with `PYTHONDONTWRITEBYTECODE=1`, `--dry-run` or `--text` when available (for example `CLOVER_LANG=en python3 packaging/clover-themes/usr/local/bin/clover-themes --dry-run apply-layout modern`).

## Repository line rules

- `main` is the **Summit LTS 26.12.40** line and APT component `main`.
- `alfa-27.01` is the **Desktop 27.01.9~alfa** line and APT component `alfa`.
- Changes for the LTS line go to `main`; changes for the alpha line go to `alfa-27.01` (and later merge to `main` when 27.01 becomes stable).
- Never put alpha versions in `main`. Verify `check-release.sh` and the APT checks before pushing.

## Commit and release conventions

- Write clear commits in Portuguese or English, one topic per commit.
- Use the `floatingskies` identity: `git -c user.name='floatingskies' -c user.email='arielcloss@gmail.com' commit ...`.
- Do not add co-authorship trailers for this project.
- Release flow: bump versions, update docs and site, run `check-release.sh` and `verify-repo.sh`, build packages/ISOs, commit, tag (`v26.12.x` on `main`, `27.01.*-alfa` on `alfa-27.01`) and push the branch and tag.
- Never commit private signing keys. The repository key lives in the `CLOVER_GPG_PRIVATE_KEY` GitHub secret.

## Documentation and translation

- New docs must exist in Portuguese (`docs/<name>.md`) and English (`docs/en/<name>.md`), linked from both indexes.
- Use simple sentences and active voice. Keep commands and package names unchanged.
- Site text must be updated in both `site/index.html` and `site/en/index.html`.

## Reporting bugs and suggesting features

Open a GitHub issue with: edition, Clover version, `clover-doctor --text` output when relevant, steps to reproduce and what you expected. Hardware tests, translations and small pull requests are welcome.
