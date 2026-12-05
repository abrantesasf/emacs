# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## O que é

Configuração pessoal do Emacs (31.1, compilado com native-comp em `/opt/emacs`). O usuário escreve em pt-BR; comentários e mensagens de commit são em português.

O repositório **é** o `~/.emacs.d` (link simbólico), e `~/.emacs` é um link para `dot_emacs`. Qualquer alteração aqui vale imediatamente para o Emacs em uso.

## Estilo (decisão do usuário, não mudar sem pedido)

- Configuração simples e tradicional: `dot_emacs` faz `(load "arquivo.el")` de cada arquivo em `config/` (que está no `load-path`). Nada de reescrita para `use-package` em todo lugar, org-babel/literate config, Doom, Spacemacs etc. O README diz: "Sim, é antigo; sim, existem jeitos melhores [...] Mas é o jeito que eu gosto."
- Todo arquivo `.el` começa com `;;-*- lexical-binding: t; -*-` seguido de um cabeçalho em caixa de comentários `;;---...;;`.
- Para desativar um módulo, comenta-se o `load` em `dot_emacs` (é o caso de `gtk.el` e `ocaml.el`), em vez de apagar o arquivo.

## Arquitetura

- **`dot_emacs`**: ponto de entrada. Configura o MELPA, chama `package-initialize`, carrega `instala_packages.el` e depois os módulos de `config/`, agrupados por assunto (aparência, edição, LaTeX, C, Common Lisp/SLIME, MIT Scheme, Arduino, Git/GPG, make). No fim ficam os blocos `custom-set-variables`/`custom-set-faces`, gerados pelo Customize.
- **Pacotes**: `config/instala_packages.el` tem a `package-list`. Os pacotes que faltam são instalados ao iniciar, e o `auto-package-update` atualiza tudo a cada 4 dias (o controle fica em `.last-package-update-day`). Um pacote novo precisa entrar na `package-list`. O Customize registra os pacotes separadamente em `package-selected-packages`, no `dot_emacs`.
- **`elpa/` é versionado** (milhares de arquivos). Os diffs de atualização de pacotes dominam o histórico, então não revise nem edite `elpa/` à mão. `eln-cache/` (native-comp) é ignorado.
- **`snippets/`**: snippets do yasnippet por modo (`c-mode`, `latex-mode`, `markdown-mode`). Eles são material de aula: cabeçalhos de C no estilo CS50, K&R e Eric Roberts, e questões da classe LaTeX `exam`.
- **Git/GPG** (`config/gitconf.el`): usa `epg-pinentry-mode 'loopback`, e a combinação foi difícil de acertar (veja o comentário no arquivo). Não mexa sem necessidade. `find-file-visit-truename`/`vc-follow-symlinks` ficam em `nil` de propósito, por causa dos links simbólicos.
- **`emacs.sh`** (chamado pelo `emacs.desktop`): faz `git pull`, abre o Emacs e, ao fechar, roda `git add .` e um commit assinado com GPG com a mensagem "Atualizações", seguido de push. Ele não faz commit se houver conflito e não faz push se o pull falhou. Por isso **tudo o que estiver no diretório e não for ignorado acaba commitado** automaticamente. Arquivos temporários (por exemplo `.swp` do Vim) precisam estar no `.gitignore`.
- **Arduino, AVR-C e ESP32** (`config/placas.el`, `config/arduino.el`, `config/avr.el`, `config/esp32.el`, carregados nessa ordem): o autocompletar é do `company-clang`, com argumentos ajustados por buffer (`setq-local company-clang-arguments`). Os outros buffers C/C++ ficam com o valor global (`nil`).
  - `placas.el`: motor genérico por FQBN do arduino-cli. Pede `arduino-cli compile --only-compilation-database` de um sketch vazio (em segundo plano, por `make-process`), filtra os argumentos do gcc (só `-I`, `-D`, `-U`, `-i*`, `-include`, `-std=` e alguns `-m`), troca os includes do sistema pelos do gcc da placa (`-nostdinc` + `-isystem`) e guarda em `~/.cache/emacs-placas/<fqbn>.eld`. O cache é descartado sozinho quando algum diretório citado deixa de existir. O clang 18 não aceita Xtensa: para ESP32, S2 e S3 usa `--target=riscv32-unknown-elf` com `-U__riscv` e as macros `__XTENSA__` etc. Os erros de `asm` do FreeRTOS não atrapalham o autocompletar.
  - `.ino` (em `c++-mode`): placa por buffer, nesta ordem: `C-c b` > comentário `// placa: <fqbn>` > `PLACA` do Makefile da pasta > `arduino-placa` (Uno). As placas da tabela `arduino-placas` usam os argumentos montados à mão (`--target=avr`, `-mmcu`, variante, `-include Arduino.h`), e qualquer outro FQBN usa o `placas.el`, mais as bibliotecas do core e `-include Arduino.h`. A verificação é refeita a cada vez que o arquivo é salvo.
  - `.c`/`.h` (em `c-mode`): são AVR-C se tiverem `#include <avr/...>` ou se o Makefile da pasta definir `MCU`. Os valores de `MCU`, `F_CPU`, `CPPFLAGS` e `CFLAGS` são pedidos ao próprio `make` (`--eval` com um alvo `emacs-var-%`, sem compilar nada). Usa a avr-libc do `avr-gcc` do PATH e `-nostdlibinc`.
  - `.c`/`.h` de ESP32 (ESP-IDF, `esp32.el`): um comentário `placa: esp32:...` ou um `PLACA` com `esp32:` no Makefile vencem o AVR-C. Sem isso, um `#include` de `freertos/`, `esp_` ou `driver/` vale só se o arquivo não for AVR-C. Os ganchos rodam com profundidade 90, depois dos do `avr.el`. Usa os cabeçalhos do IDF que vêm no core esp32; o ESP-IDF não está instalado.
  - `C-c b` chama `ajustar-placa`, definida em `avr.el`: em C do ESP32 pergunta a placa ESP32, em AVR-C o microcontrolador, nos `.ino` a placa (tabela AVR + placas do `arduino-cli board listall`, como "Nome [fqbn]", ou um FQBN digitado). Fora desses buffers, muda a placa padrão dos `.ino`. A placa ou o chip aparecem em `mode-line-misc-info`, com " ..." enquanto o arduino-cli trabalha.
  - O arduino-cli só está no PATH dos terminais (o `.bashrc` sai cedo se não for interativo), por isso o `placas.el` tem o fallback `/opt/arduino-cli/arduino-cli`.
- **Portabilidade**: a configuração é usada em várias máquinas, com nomes de HOME diferentes. Não escreva `/home/<usuário>` em nenhum arquivo; use `~`, `$HOME` ou `expand-file-name`. Em `.desktop`, use `Exec=sh -c "\\$HOME/..."`.
- **`comando_configure.txt`**: instruções para compilar o próprio Emacs (libgccjit, `./configure`, `make`, `make install` e o link `/opt/emacs`).

## Verificação

Não há testes nem build. Para validar uma alteração:

```sh
# Balanceamento de parênteses de um arquivo:
/opt/emacs/bin/emacs -Q --batch --eval '(with-temp-buffer (insert-file-contents "config/X.el") (emacs-lisp-mode) (check-parens))'

# Carrega a configuração inteira em modo batch (erros aparecem na saída):
/opt/emacs/bin/emacs --batch -l ~/.emacs
```

O carregamento em batch pode acessar a rede: ele instala pacotes que faltam e às vezes dispara a atualização automática.

Em batch, o `format-mode-line` sempre devolve vazio. Para testar a mode line, rode o Emacs real em modo terminal com `script -qec "/opt/emacs/bin/emacs -nw -l ~/.emacs -l teste.el" /dev/null`. O `teste.el` usa um `run-at-time`, grava o resultado num arquivo e termina com `kill-emacs`. Para testar o autocompletar em batch, chame `(company-clang 'init)` antes de pedir os candidatos: o backend é assíncrono e devolve `(:async . função)`.

## Regras de trabalho (pedido do usuário)

- Não faça `git commit` nem `git push`. Quando um commit for necessário, sugira a mensagem: uma linha de resumo, uma linha em branco e o corpo detalhado. O usuário faz o commit manualmente.
- Tabelas sempre em texto puro, alinhadas com espaços num bloco de código, com no máximo 80 colunas. Nunca use tabela markdown.

## Pendências e histórico

- `TODO.md`: pendências abertas e histórico resumido. É o registro mantido pelo Claude.
- `historico/AAAAMMDD.txt`: transcrição de cada sessão de trabalho com o Claude, que o próprio usuário salva para registro (pedidos e respostas na íntegra). É do usuário, então não edite. Os cabeçalhos `ABRANTES (...)` e `CLAUDE (...)`, com timestamp ISO 8601, são inseridos por `C-c a` e `C-c c` (`config/historico.el`). Pode ser lido para recuperar contexto e decisões. O backup do Emacs (`*~`) já é ignorado pelo `.gitignore`.
- Possibilidade futura anotada no `TODO.md`: o mecanismo por FQBN do `placas.el` substituir a tabela fixa `arduino-placas` do AVR.
