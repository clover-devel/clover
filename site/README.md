# Wolf-Fi OS: site oficial (repositório separado)

Site estático da distro Wolf-Fi OS, mantido no repositório separado
`wolf-fi-os-maintainers/site` e publicado em:

- Site: `https://wolf-fi-os-maintainers.github.io/site/`
- Repositório do site: `https://github.com/wolf-fi-os-maintainers/site`

O repositório principal da distro é `https://github.com/wolf-fi-os-maintainers/wolf-fi`.
O repositório APT assinado fica na branch `gh-pages` de `wolf-fi-os-maintainers/wolf-fi`:
`https://wolf-fi-os-maintainers.github.io/wolf-fi/debian`.

## Conteúdo

- `index.html`: página inicial em português. A versão `{{WOLF_FI_VERSION}}` e o
  total de pacotes `{{REPO_PACKAGE_COUNT}}` são substituídos no build.
- `en/index.html`: página inicial em inglês, com o mesmo conteúdo e o seletor
  de idioma.
- `assets/`: CSS, JS, logo, capturas e papéis de parede usados pelo site.
- `build.py`: gera `public/index.html` e `public/en/index.html` com os
  placeholders preenchidos e copia `assets/`.
- `.github/workflows/pages.yml`: busca `VERSION` em `wolf-fi-os-maintainers/wolf-fi` e o
  total de pacotes em `packages.manifest` do repositório APT, roda `build.py` e
  publica no GitHub Pages.

## Testar localmente

```bash
python3 build.py --out /tmp/wolf-fi-site --version 26.12.16 --count 22
python3 -m http.server -d /tmp/wolf-fi-site 8000
```

## Publicar mudanças

O site é desenvolvido no diretório `site/` do repositório principal e
exportado para este repositório separado com:

```bash
bash scripts/publish-site.sh            # mostra o plano
bash scripts/publish-site.sh --apply    # envia site/ para wolf-fi-os-maintainers/site
```

O workflow `.github/workflows/pages.yml` roda sozinho no push para `main`.
