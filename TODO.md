# TODO

Pendências da configuração do Emacs. Marque com `[x]` ao concluir e mova
o item para o histórico, no fim do arquivo.

## Pendências abertas

### Ações manuais (fora do repositório)

- [ ] Copiar de novo o atalho da área de trabalho, que é uma cópia antiga
      (ainda com `/home/abrantesasf` fixo no `Exec`):
      `cp ~/.emacs.d/emacs.desktop ~/Desktop/` (no GNOME, talvez seja
      preciso "Permitir execução" de novo). Repetir em cada máquina.

### Portabilidade

- [ ] Caminhos fixos em `/opt` (não dependem do HOME, mas exigem os
      programas instalados no mesmo lugar em todas as máquinas). Avaliar
      trocar por `executable-find` (os três diretórios já estão no PATH):
      - `config/mit_scheme.el`: `/opt/mit-scheme-12.1-x86-64/bin/mit-scheme`
        (inclui a versão no caminho);
      - `config/slime_config.el`: `/opt/sbcl/bin/sbcl`, `/opt/cmucl/bin/cmucl`;
      - `emacs.sh` e `emacs.desktop`: `/opt/emacs/bin/emacs`.

### Arduino / AVR-C (ideias, nenhuma é obrigatória)

- [ ] Lembrar a última placa escolhida com `C-c b` entre sessões (hoje
      volta sempre para o Arduino Uno; idem para o microcontrolador
      escolhido manualmente num buffer AVR-C).
- [ ] ESP32: o core `esp32:esp32` está instalado no arduino-cli, mas o
      autocompletar só conhece placas AVR (`arduino-placas` em
      `config/arduino.el`). Suporte ao ESP32 exigiria outro target do
      clang (Xtensa/RISC-V) e outros includes.
- [ ] AVR-C: o Makefile só é procurado na pasta do próprio arquivo, não
      nas pastas acima. Estender se houver projetos com o `.c` em
      subpastas (por exemplo `src/`).
- [ ] Toolchain da Microchip em `~/x-tools` (avr-gcc 15.1, avr-libc 2.2.1)
      não é usado: os Makefiles e o autocompletar usam o `/usr/bin/avr-gcc`
      (7.3.0). Se os Makefiles migrarem, o `avr.el` acompanha sozinho (usa
      o `avr-gcc` do PATH).
- [ ] Pacotes instalados e não usados: `company-arduino` (está na
      `package-list`) e as dependências `irony`, `company-irony` e
      `company-c-headers`. O autocompletar do Arduino é feito pelo
      `company-clang`. Decidir se saem da lista.

## Histórico

### 2026-11-30

- [x] Autocompletar para AVR-C puro: novo `config/avr.el` (commit
      `51460e2d`). Detecta AVR-C por `#include <avr/...>` ou Makefile com
      `MCU`; microcontrolador por `C-c b` > Makefile > `avr-mcu-padrao`;
      aproveita `F_CPU` e os `-I`/`-D` do Makefile; mode line mostra
      `[AVR <chip>]`.
- [x] HOME fixo removido do `emacs.desktop` (`Exec=sh -c "\\$HOME/..."`)
      e do `dot_vimrc` (commit `23e92a55`).

### 2026-11-29

- [x] Criados `CLAUDE.md` e `TODO.md` (commit `8c637e2c`).
- [x] Listas de pacotes sincronizadas: `xterm-color`, `polymode`,
      `poly-noweb`, `poly-markdown` e `poly-R` adicionados à `package-list`.
- [x] `transient/history.el` foi para o `.gitignore` e saiu do índice.
- [x] `config/gtk.el` e `config/ocaml.el` mantidos, com o `load` comentado
      (decisão: não remover).
- [x] Autocompletar para Arduino nos `.ino` (`config/arduino.el`), com
      escolha da placa por `C-c b` (lista `arduino-placas`, padrão Uno) e
      placa atual na mode line (commits automáticos `f10ccc33`, `9f57ecfd`).
