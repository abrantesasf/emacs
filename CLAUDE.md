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

## Pendências

Veja `TODO.md`.
