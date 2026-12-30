# Wolf-Fi Server

**Português** | [English](en/servidor.md)

O **Wolf-Fi Server** é a edição para servidores, homelabs e ambientes corporativos. A base é o **Devuan Excalibur estável** (Debian 13 sem `systemd`), com SysVinit, kernel LTS e **sem ambiente gráfico**.

ISO: `wolf-fi-server-amd64.iso` (híbrida BIOS + UEFI, live e instalador).

## O que vem pronto

- SSH (`openssh-server`), `ufw`, `fail2ban`, `cron`, `rsyslog`, `unattended-upgrades`, `borgbackup`.
- Rede por `network-manager` em modo texto (`nmcli`/`nmtui`), com `nftables`/`ufw`.
- Ferramentas: `tmux`, `screen`, `htop`, `ncdu`, `sysstat`, `lm-sensors`, `smartmontools`, `rsync`, `jq`, `git`, `gnupg`, `nfs-common`, `cifs-utils`, `sshfs`, `testdisk`, `gddrescue`.
- Firmware e microcódigo de CPU, kernel LTS, `zram` e `wolf-fi-bootcheck` (SysVinit).
- Repositório APT do Wolf-Fi assinado, com chave e pin 600.

## Instalação

No live, o login é `wolf-fi` e a senha é `wolf-fi` (aparece também no `/etc/issue` do console). Rode:

```bash
sudo wolf-fi-server-install     # abre o Calamares num X11 mínimo (openbox), sem DE
```

O Calamares cria partições (BIOS/UEFI), instala o sistema, configura usuário, teclado, rede e GRUB. Ao final, o instalador e o X11 mínimo usado por ele são removidos do sistema instalado. O sistema inicia em console de texto com SSH ativo.

## COMANDOS (`wolf-fi-server`)

Todo comando mostra o comando exato antes de rodar. Use `--dry-run` para só ver os comandos.

```text
wolf-fi-server status                        visão geral (host, kernel, init, memória, SSH, firewall)
wolf-fi-server doctor                        checagem de saúde somente leitura
wolf-fi-server service list                  serviços /etc/init.d e estado no boot
wolf-fi-server service start|stop|restart|enable|disable NOME
wolf-fi-server ssh status|enable|disable     SSH no boot
wolf-fi-server ssh port 2222                 muda a porta (drop-in em /etc/ssh/sshd_config.d)
wolf-fi-server ssh root-login off            bloqueia login direto como root
wolf-fi-server firewall status|enable|disable
wolf-fi-server firewall allow|deny|delete SPEC
wolf-fi-server user list|add NOME [--sudo]|del NOME|passwd NOME
wolf-fi-server share list|add CAMINHO NOME|remove NOME   (Samba)
wolf-fi-server homelab list|install APP|remove APP
wolf-fi-server enterprise check|harden
wolf-fi-server install                       abre o instalador (modo live)
```

### Homelab

`wolf-fi-server homelab list` mostra os apps prontos: `files` (Samba), `web` (nginx), `dns` (BIND), `dhcp` (ISC DHCP), `vpn` (WireGuard), `backup` (Borg), `media` (Transmission), `monitor` (Glances) e `print` (CUPS). O `install` instala pelo APT, habilita com `update-rc.d` e mostra o próximo passo.

### Enterprise

- `wolf-fi-server enterprise check` lista o que falta para um servidor mais seguro.
- `wolf-fi-server enterprise harden` aplica:
  - SSH sem login de root, `MaxAuthTries 4`, sem X11 forwarding;
  - `sysctl` de rede e kernel (rp_filter, syncookies, redirects, dmesg_restrict);
  - `unattended-upgrades` ligado (via cron, sem systemd);
  - `ufw` com entrada negada por padrão e SSH liberado.

Teste um login SSH novo antes de fechar a sessão atual.

## Por que não é só um Debian Server

- Sem `systemd`: SysVinit, `update-rc.d` e `/etc/init.d` em todo lugar.
- Tema, GRUB, MOTD, repositório e identidade Wolf-Fi prontos.
- Helpers de sysadmin, homelab e enterprise em um comando só, todos com `--dry-run`.
- Kernel LTS e atualizações conservadoras (sem backports por padrão).
- Um `wolf-fi-doctor` e um instalador com a marca Wolf-Fi.

## Build

```bash
make build-server
bash scripts/verify-repo.sh --iso dist/wolf-fi-server-amd64.iso
```
