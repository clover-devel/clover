# Migrar do Clover para o Wolf-Fi OS

**Português** | [English](en/migrar-do-clover.md)

O Clover é a base anterior do Wolf-Fi OS. Quem está no Clover pode trocar para
o Wolf-Fi sem reinstalar o sistema: o script `wolf-fi-migrate-from-clover`
remove os pacotes, repositórios e arquivos visuais do Clover, instala o
repositório e os pacotes do Wolf-Fi, aplica a identidade e o visual Pop e
confere o resultado.

Nada em `/home` é apagado. Um backup de `/etc` e da lista de pacotes é feito
antes de qualquer mudança, e dá para voltar atrás com `--rollback`.

## Antes de começar

- É preciso ter internet e uma conta com `sudo` (administrador).
- Faça backup dos seus arquivos importantes. A migração mexe no sistema; seus
  dados pessoais ficam, mas uma cópia é sempre bom ter.
- Feche os programas abertos. A migração para serviços do Clover e troca
  pacotes; reinicie no final.
- Confira que o script está instalado:

```bash
which wolf-fi-migrate-from-clover
# /usr/local/bin/wolf-fi-migrate-from-clover
```

Se o comando não existir, instale o pacote que traz o script:

```bash
sudo apt install --reinstall wolf-fi-magic
```

## 1. Veja o estado do sistema

```bash
wolf-fi-migrate-from-clover --check
```

O comando não muda nada. Ele mostra se o Clover foi detectado, quantos
pacotes do Clover estão instalados e se o repositório do Wolf-Fi já existe.

## 2. Veja o que será feito

```bash
wolf-fi-migrate-from-clover --dry-run
```

O `--dry-run` mostra os comandos (como `apt-get purge` e `apt-get install`)
sem executar nenhum deles.

## 3. Migre

```bash
sudo wolf-fi-migrate-from-clover
```

O script faz, nesta ordem:

1. Salva `/etc` e a lista de pacotes em `/var/backups/wolf-fi/`:
   - `wolf-fi-clover-etc-<data>.tar.gz` (backup do `/etc`)
   - `wolf-fi-clover-etc-<data>.packages` (lista do que foi removido e do que
     foi instalado)
2. Para os serviços do Clover e remove a inicialização automática deles.
3. Remove os pacotes do Clover (`clover-*`) e o gerenciador de login antigo.
4. Remove as entradas antigas do repositório do Clover e reinstala o
   repositório assinado do Wolf-Fi.
5. Instala o Wolf-Fi e os pacotes da sua edição (Desktop, Summit, Server ou
   Netinstall).
6. Aplica a identidade do Wolf-Fi (os-release, GRUB, SDDM, Plasma) e o visual
   Wolf-Fi Pop.
7. Move os ajustes antigos do Clover para
   `~/.local/share/wolf-fi/migrated-from-clover`.
8. Confere o resultado e mostra as verificações.

No final aparece:

```
Migration done. Reboot to start Wolf-Fi OS.
```

Reinicie:

```bash
sudo reboot
```

## 4. Confira depois do reinício

```bash
wolf-fi-migrate-from-clover --verify
```

Também vale rodar a verificação geral do sistema:

```bash
wolf-fi-doctor
```

## Se algo der errado: voltar atrás

O script guarda o backup. Para restaurar:

```bash
sudo wolf-fi-migrate-from-clover --rollback
```

Sem argumento, ele usa o backup mais recente de `/var/backups/wolf-fi/`.
Para escolher um arquivo:

```bash
sudo wolf-fi-migrate-from-clover --rollback /var/backups/wolf-fi/wolf-fi-clover-etc-<data>.tar.gz
```

O `--rollback` restaura o `/etc` e reinstala o Clover de volta. Depois disso,
reinicie.

A lista dos backups fica em:

```bash
ls -lh /var/backups/wolf-fi/
```

## Comandos resumidos

| Situação | Comando |
|---|---|
| Ver o estado (não muda nada) | `wolf-fi-migrate-from-clover --check` |
| Ver os comandos (não muda nada) | `wolf-fi-migrate-from-clover --dry-run` |
| Migrar de verdade | `sudo wolf-fi-migrate-from-clover` |
| Conferir o resultado | `wolf-fi-migrate-from-clover --verify` |
| Voltar para o Clover | `sudo wolf-fi-migrate-from-clover --rollback` |
| Ajuda | `wolf-fi-migrate-from-clover --help` |

## Perguntas comuns

**Preciso reinstalar o sistema?**
Não. O script troca os pacotes e o repositório direto no sistema atual.

**Meus arquivos são apagados?**
Não. `/home` fica como está. Os ajustes antigos do Clover são movidos para
`~/.local/share/wolf-fi/migrated-from-clover`.

**Posso usar o `sudo wolf-fi-migrate`?**
Sim. Se o `wolf-fi-migrate` encontrar o Clover, ele chama o
`wolf-fi-migrate-from-clover` sozinho.

**O script bloqueia alguma coisa?**
O `wolf-fi-apt-guard` continua ativo. O script libera a remoção apenas dos
pacotes `clover-*`, e só durante a migração; os pacotes protegidos do Wolf-Fi
continuam bloqueados.

**E se a migração parar no meio?**
Rode `sudo wolf-fi-migrate-from-clover --rollback` e depois tente de novo. O
backup mais recente fica em `/var/backups/wolf-fi/`.
