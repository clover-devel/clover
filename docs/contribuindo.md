# Como contribuir com o Clover GNU/Linux

**Português** | [English](en/contributing.md)

Obrigado por querer ajudar. O Clover é tocado por pouca gente e tem arquivo
para todo lado, então este guia tenta poupar você de descobrir o repositório
inteiro na base do susto.

Este guia mostra onde está cada coisa, como testar mudanças e como preparar
uma versão com segurança.

Ao participar, siga o [Código de Conduta](../CODE_OF_CONDUCT.md) e consulte o
[Manifesto Clover](manifesto-clover.md), que descreve os princípios do projeto.

## Mapa do repositório

| Caminho | O que fica aqui |
|---|---|
| `packaging/` | Fontes de cada pacote `.deb` local (`DEBIAN/` + arquivos). Edite ferramentas aqui. |
| `config/` | Listas de pacotes, fontes do Devuan, preferências do APT e definições das edições (`config/editions/`). |
| `assets/` | Fontes dos ícones e das artes originais de wallpapers. |
| `scripts/` | Build da ISO, construtor de pacotes, construtor do repositório, verificação e scripts de release. |
| `upstream/` | `rebuild.conf` e patches de pacotes upstream recompilados como `<versao>+cloverN`. |
| `site/` | Fonte do site oficial (publicado em `clover-devel/site`). `site/index.html` é pt-BR e `site/en/index.html` é inglês. |
| `docs/` | Documentação em português; `docs/en/` tem a tradução em inglês. |
| `repo/` | Chave pública do repositório e `clover.list`. |
| `.github/workflows/` | CI: builds das ISOs, repositório APT e publicação do site. |
| `org-profile/` | Fonte do perfil da organização `clover-devel`. |

## Onde mudar o quê

- **Comportamento ou texto das ferramentas:** `packaging/clover-magic/usr/local/bin/` (`central-clover` é a Sucuri; `clover_i18n.py` tem textos pt-BR; `clover_ui.py` é a UI compartilhada).
- **Tema padrão, arquivos skel e wallpapers:** `packaging/clover-base-config/`.
- As edições oficiais são Desktop e Summit, definidas em `config/editions/`; não crie camadas de imagem para versões descontinuadas.
- **Instalador Calamares:** `packaging/clover-calamares/`.
- **Listas de pacotes por edição:** `config/packages.list` (Desktop), `config/packages-summit.list` e `config/editions/{desktop,summit}.env`.
- **Textos do site:** `site/index.html` e `site/en/index.html` (mantenha os dois idiomas iguais).
- **Documentação:** arquivo em português em `docs/` e espelho em inglês em `docs/en/` (mantenha os dois iguais).

## Verificações locais

```bash
bash scripts/check-release.sh          # consistência de versão em pacotes, site e docs
bash scripts/verify-repo.sh --no-iso   # lint, empacotamento, políticas, dry-runs e site
python3 -m py_compile <script-python-alterado>
bash -n <script-shell-alterado>
```

Remova qualquer `__pycache__` criado pelos testes antes de commitar. O `verify-repo.sh` recusa imagens soltas na raiz: fontes ficam em `assets/` e as cópias instaladas em `packaging/`.

## Gerar pacotes e testar

```bash
bash scripts/make-local-pkgs.sh /tmp/clover-pkgs
ls /tmp/clover-pkgs
# inspecionar um pacote:
dpkg-deb -c /tmp/clover-pkgs/clover-magic_*.deb
# testar instalação num sistema descartável ou gerar a ISO:
sudo make build
make verify
```

Para testar um binário sem instalar, rode com `PYTHONDONTWRITEBYTECODE=1`, `--dry-run` ou `--text` quando existir (por exemplo `CLOVER_LANG=pt-BR python3 packaging/clover-themes/usr/local/bin/clover-themes --dry-run apply-layout modern`).

## Regras das linhas do repositório

- `main` é a linha **Summit LTS 26.12.40** e o componente APT `main`.
- `alfa-27.01` é a linha **Desktop 27.01.9~alfa** e o componente APT `alfa`.
- Mudanças da linha LTS vão para `main`; mudanças da linha alfa vão para `alfa-27.01` (e depois são integradas em `main` quando a 27.01 ficar estável).
- Nunca coloque versão alfa em `main`. Rode `check-release.sh` e as verificações do APT antes de enviar.

## Convenções de commit e release

- Escreva commits claros em português ou inglês, um assunto por commit.
- Use a identidade `floatingskies`: `git -c user.name='floatingskies' -c user.email='arielcloss@gmail.com' commit ...`.
- Não adicione trailers de coautoria neste projeto.
- Fluxo de release: suba versões, atualize docs e site, rode `check-release.sh` e `verify-repo.sh`, gere pacotes/ISOs, faça o commit, crie a tag (`v26.12.x` em `main`, `27.01.*-alfa` em `alfa-27.01`) e envie a branch e a tag.
- Nunca faça commit de chave privada. A chave de assinatura fica no secret `CLOVER_GPG_PRIVATE_KEY` do GitHub Actions.

## Documentação e tradução

- Todo doc novo precisa existir em português (`docs/<nome>.md`) e inglês (`docs/en/<nome>.md`), com link nos dois índices.
- Use frases simples e voz ativa. Mantenha comandos e nomes de pacotes sem tradução.
- Textos do site precisam ser atualizados em `site/index.html` e `site/en/index.html`.

## Relatar bugs e sugerir recursos

Abra uma issue no GitHub com: edição, versão do Clover, saída de `clover-doctor --text` quando fizer sentido, passos para reproduzir e o resultado esperado. Testes de hardware, traduções e pull requests pequenos são bem-vindos.
