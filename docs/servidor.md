# Ferramentas de administração de servidores

**Português** | [English](en/servidor.md)

Não existe ISO Server do Clover, apesar de ainda haver ferramentas para
administrar servidores. O pacote opcional `clover-server` funciona em
instalações Devuan/Clover e cuida de serviços, SSH, firewall, usuários e
homelabs. Sem imagem separada e sem fingir que um punhado de scripts é uma
equipe de operações.

## O que vem pronto

- SSH (`openssh-server`), `ufw`, `fail2ban`, `cron`, `rsyslog`, `unattended-upgrades`, `borgbackup`.
- Rede por `network-manager` em modo texto (`nmcli`/`nmtui`), com `nftables`/`ufw`.
- Ferramentas: `tmux`, `screen`, `htop`, `ncdu`, `sysstat`, `lm-sensors`, `smartmontools`, `rsync`, `jq`, `git`, `gnupg`, `nfs-common`, `cifs-utils`, `sshfs`, `testdisk`, `gddrescue`.
- Firmware e microcódigo de CPU, kernel LTS, `zram` e `clover-bootcheck` (SysVinit).
- Repositório APT do Clover assinado, com chave e pin 600.

Instale o pacote `clover-server` pelo repositório APT do Clover. Os comandos abaixo têm suporte a `--dry-run` para inspecionar as ações antes de aplicá-las.

## COMANDOS (`clover-server`)

Todo comando mostra o comando exato antes de rodar. Use `--dry-run` para só ver os comandos.

```text
clover-server status                        visão geral (host, kernel, init, memória, SSH, firewall)
clover-server doctor                        checagem de saúde somente leitura
clover-server service list                  serviços /etc/init.d e estado no boot
clover-server service start|stop|restart|enable|disable NOME
clover-server ssh status|enable|disable     SSH no boot
clover-server ssh port 2222                 muda a porta (drop-in em /etc/ssh/sshd_config.d)
clover-server ssh root-login off            bloqueia login direto como root
clover-server firewall status|enable|disable
clover-server firewall allow|deny|delete SPEC
clover-server user list|add NOME [--sudo]|del NOME|passwd NOME
clover-server share list|add CAMINHO NOME|remove NOME   (Samba)
clover-server homelab list|install APP|remove APP
clover-server enterprise check|harden
```

### Homelab

`clover-server homelab list` mostra os apps prontos: `files` (Samba), `web` (nginx), `dns` (BIND), `dhcp` (ISC DHCP), `vpn` (WireGuard), `backup` (Borg), `media` (Transmission), `monitor` (Glances) e `print` (CUPS). O `install` instala pelo APT, habilita com `update-rc.d` e mostra o próximo passo.

### Enterprise

- `clover-server enterprise check` lista o que falta para um servidor mais seguro.
- `clover-server enterprise harden` aplica:
  - SSH sem login de root, `MaxAuthTries 4`, sem X11 forwarding;
  - `sysctl` de rede e kernel (rp_filter, syncookies, redirects, dmesg_restrict);
  - `unattended-upgrades` ligado (via cron, sem systemd);
  - `ufw` com entrada negada por padrão e SSH liberado.

Teste um login SSH novo antes de fechar a sessão atual.

O perfil `infra` do `clover-profile` também instala ferramentas de rede; esses helpers não representam uma edição ou imagem separada.
