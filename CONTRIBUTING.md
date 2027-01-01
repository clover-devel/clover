# Contributing to Clover GNU/Linux / Como contribuir

**Português** | **English**

- [Guia completo em português](docs/contribuindo.md)
- [Full English guide](docs/en/contributing.md)
- [Manifesto Clover](docs/manifesto-clover.md)
- [Código de Conduta](CODE_OF_CONDUCT.md)

## Quick start

```bash
bash scripts/check-release.sh
bash scripts/verify-repo.sh --no-iso
bash scripts/make-local-pkgs.sh /tmp/clover-pkgs
```

Mapa rápido / Quick map:

| Path | Purpose |
|---|---|
| `packaging/` | Local `.deb` packages (tools, configs, themes, wallpapers) |
| `config/` | Package lists, Devuan sources and edition definitions |
| `assets/` | Source icons and wallpaper artwork |
| `scripts/` | ISO build, package/repository builders and verification |
| `upstream/` | Patches and list for `+cloverN` upstream rebuilds |
| `site/` | Website source (pt-BR `site/index.html`, English `site/en/index.html`) |
| `docs/` | Portuguese docs; `docs/en/` has English translations |
| `.github/workflows/` | CI builds and publishing |

Keep `main` for the Summit LTS line (`26.12.40`) and `alfa-27.01` for the Desktop/Lite alpha line (`27.01.9~alfa`). Update Portuguese and English docs and both site pages together. Use `git -c user.name='floatingskies' -c user.email='arielcloss@gmail.com'` and never commit private keys.
