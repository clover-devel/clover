# Perfil da organização Wolf-Fi OS Maintainers

Este diretório é a fonte do perfil público da organização
[`wolf-fi-os-maintainers`](https://github.com/wolf-fi-os-maintainers) no GitHub.

- `profile/README.md` é publicado no repositório especial
  [`wolf-fi-os-maintainers/.github`](https://github.com/wolf-fi-os-maintainers/.github) como
  `profile/README.md`.
- O script `scripts/migrate-to-wolf-fi-os-maintainers.sh` cria o repositório `.github`
  (se faltar) e envia `org-profile/` para `main`.

Para atualizar o perfil:

```bash
bash scripts/migrate-to-wolf-fi-os-maintainers.sh --apply --skip-transfer --skip-push --skip-site
```
