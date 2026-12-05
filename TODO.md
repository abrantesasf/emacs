# TODO

Pendências da configuração do Emacs. Marque com `[x]` ao concluir e mova
o item para o histórico, no fim do arquivo.

## Pendências abertas

### Portabilidade

- [ ] Caminhos fixos em `/opt` (não dependem do HOME, mas exigem os
      programas instalados no mesmo lugar em todas as máquinas). Avaliar
      trocar por `executable-find` (os três diretórios já estão no PATH):
      - `config/mit_scheme.el`: `/opt/mit-scheme-12.1-x86-64/bin/mit-scheme`
        (inclui a versão no caminho);
      - `config/slime_config.el`: `/opt/sbcl/bin/sbcl`, `/opt/cmucl/bin/cmucl`;
      - `emacs.sh` e `emacs.desktop`: `/opt/emacs/bin/emacs`;
      - `config/placas.el`: fallback `/opt/arduino-cli/arduino-cli` (o
        arduino-cli só entra no PATH pelo `.bashrc`, que o Emacs aberto
        pelo `emacs.desktop` não lê).

### Arduino / AVR-C / ESP32 / STM32 (ideias, nenhuma é obrigatória)

- [ ] Lembrar a última placa escolhida com `C-c b` entre sessões (hoje
      volta sempre para o Arduino Uno; idem para o microcontrolador
      escolhido manualmente num buffer AVR-C).
- [ ] STM32: o `placas.el` já trata `arm-none-eabi` (`--target=arm-none-eabi`
      com `-mcpu`, `-mthumb`, `-mfloat-abi`, `-mfpu`), mas falta instalar
      o core (stm32duino) e testar. Para C puro (HAL/CubeMX, sem Arduino),
      falta a detecção dos `.c`, como em `esp32.el`.
- [ ] ESP32 em `.cpp`/`.hpp` (fora de `.ino`) não é detectado; só `.ino` e
      `.c`/`.h`.
- [ ] Possibilidade futura: o mesmo mecanismo por FQBN do `placas.el`
      substituir a tabela fixa `arduino-placas` do AVR (`config/arduino.el`).
      Já funciona: um FQBN `arduino:avr:...` no Makefile ou no comentário
      passa pelo `placas.el` (testado com `arduino:avr:mega`).
      - A favor: uma lógica só para todas as placas; todas as placas AVR
        instaladas (não só as 19 da tabela), com `-mmcu`, `F_CPU`,
        variante e defines tirados do próprio core; a tabela deixa de
        precisar de manutenção.
      - Contra: alguns segundos na primeira vez de cada placa em cada
        máquina (depois fica no cache); depende do arduino-cli; a tabela
        hoje é instantânea e não precisa de processo externo.
      - Como fazer: trocar os nomes da tabela por FQBNs (Uno =
        `arduino:avr:uno`), fazer `arduino-placa` ser um FQBN e deixar o
        `arduino-configurar-buffer` sempre no ramo do `placas.el`.
- [ ] Uma placa escolhida com `C-c b` vale só para o buffer (antes valia
      para todos os `.ino`). Se fizer falta, lembrar por pasta ou entre
      sessões (ver o item de lembrar a placa, acima).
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

### 2026-12-05

- [x] `config/historico.el`: `C-c a` e `C-c c` inserem, em qualquer
      buffer, os cabeçalhos `ABRANTES (...)` e `CLAUDE (...)` do
      `historico/`, com timestamp ISO 8601 (`2026-12-05T00:47:11-03:00`)
      e sublinhado de `=` do mesmo comprimento. Feito em Elisp, e não com
      yasnippet, para valer em todos os modos e calcular o sublinhado.
      Testado em batch (nenhum modo usado ocupa essas teclas) e pelo
      usuário no Emacs em uso (commit `ffc86599`).
- [x] Sessão de 04-05/12 começou com a revisão do estado do projeto:
      nenhuma pendência bloqueante; todas as do topo são opcionais.

### 2026-12-03

- [x] `config/imprimir_pdf.el` (`C-c p`): PostScript gerado em A4
      (`ps-paper-type` padrão era Carta e o `ps2pdf` convertia para A4,
      deixando a margem direita quase zero); PDF agora é `arq.ext.pdf`
      (mantém a extensão); versão em preto e branco com `C-c P` ou
      `C-u C-c p` (sem cores, cabeçalho sem fundo cinza). Testado em batch.

### 2026-11-30 (ESP32)

- [x] Diretório `historico/` criado pelo usuário: a transcrição de cada
      sessão de trabalho com o Claude (`AAAAMMDD.txt`), para registro
      próprio, além deste TODO.md.
- [x] Autocompletar para ESP32 (commit `048ebeae`). Opção "A2", escolhida
      entre: A1 ler os arquivos do core, A2 pedir ao arduino-cli, B clangd
      via eglot, C arduino-language-server, D esp-clang. Argumentos pedidos
      ao arduino-cli por FQBN, com cache em `~/.cache/emacs-placas/`:
      novo `config/placas.el` (motor genérico) e `config/esp32.el` (`.c`/`.h`
      de ESP-IDF). Nos `.ino`, placa por buffer: `C-c b` > comentário
      `// placa: <fqbn>` > `PLACA` do Makefile > Uno. Nos `.c`: comentário ou
      Makefile com `esp32:` (vencem o AVR-C), ou `#include` de `freertos/`,
      `esp_`, `driver/`. Clang 18 não tem Xtensa: truque com
      `--target=riscv32` e macros `__XTENSA__`. Testado em batch (ESP32,
      C3, S3, Mega via Makefile, Uno, AVR-C, C comum) e na mode line.

### 2026-11-30

- [x] Atalho da área de trabalho copiado de novo nesta máquina
      (`cp ~/.emacs.d/emacs.desktop ~/Desktop/`); o novo `Exec` com
      `$HOME` foi testado e funcionou. Nas outras máquinas, basta copiar
      do mesmo jeito (como diz o README).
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
