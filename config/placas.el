;;-*- lexical-binding: t; -*-
;;----------------------------------------------------------;;
;; Argumentos do clang para qualquer placa do arduino-cli (por FQBN)
;;----------------------------------------------------------;;
;; Usado pelo autocompletar (company-clang) das placas que não estão na
;; tabela fixa do AVR (arduino.el): ESP32 e, no futuro, STM32 etc.
;;
;; Uma placa é identificada pelo FQBN do arduino-cli, como
;; "esp32:esp32:esp32" (lista completa: arduino-cli board listall).
;; Para descobrir os argumentos de compilação da placa, o Emacs pede ao
;; arduino-cli o "compilation database" de um sketch vazio (opção
;; --only-compilation-database, que não compila nada). Isso leva alguns
;; segundos e roda em segundo plano. O resultado fica guardado em
;; ~/.cache/emacs-placas/ (fora do repositório): uma vez por placa e por
;; máquina, refeito sozinho quando o core é atualizado e os caminhos
;; antigos deixam de existir.
;;
;; Dos argumentos do gcc da placa ficam só os que o clang entende e que
;; importam para o autocompletar (-I, -D, -include, -std etc.). Os
;; cabeçalhos do sistema (libc, libstdc++) são os do próprio gcc da placa.
;;
;; O clang 18 não aceita o alvo Xtensa (ESP32, ESP32-S2 e ESP32-S3). Para
;; esses chips o clang finge ser um RISC-V de 32 bits (mesmos tamanhos de
;; int, long e ponteiro; char sem sinal), com as macros do Xtensa
;; definidas. Só alguns trechos de asm do FreeRTOS dão erro, o que não
;; atrapalha o autocompletar.
;;
;; A placa de um arquivo também pode ser indicada:
;;   - num comentário do próprio código:  // placa: esp32:esp32:esp32
;;   - na variável PLACA do Makefile:       PLACA := "esp32:esp32:esp32"

(require 'json)
(require 'seq)
(require 'subr-x)

;; O arduino-cli costuma estar no PATH só nos terminais (ver ~/.bashrc);
;; o Emacs aberto pelo emacs.desktop pode não enxergá-lo.
(defvar placa-arduino-cli
  (or (executable-find "arduino-cli") "/opt/arduino-cli/arduino-cli")
  "Programa arduino-cli.")

(defvar placa-diretorio-cache
  (expand-file-name "emacs-placas" (or (getenv "XDG_CACHE_HOME") "~/.cache"))
  "Onde ficam os argumentos já calculados de cada placa.")

(defvar placa--argumentos (make-hash-table :test 'equal)
  "FQBN -> plist (:c ARGS :c++ ARGS), prontos para o clang.")
(defvar placa--pendentes (make-hash-table :test 'equal)
  "FQBN -> funções que esperam os argumentos da placa.")
(defvar placa--lista-cache nil
  "Lista de (FQBN . NOME) das placas instaladas no arduino-cli.")


;;; Lista de placas, comentário e Makefile

(defun placa-lista ()
  "Lista de (FQBN . NOME) das placas dos cores instalados no arduino-cli."
  (or placa--lista-cache
      (setq placa--lista-cache
            (with-temp-buffer
              (when (and (file-executable-p placa-arduino-cli)
                         (eq 0 (call-process placa-arduino-cli nil '(t nil) nil
                                             "board" "listall" "--format" "json")))
                (goto-char (point-min))
                (mapcar (lambda (b) (cons (alist-get 'fqbn b) (alist-get 'name b)))
                        (alist-get 'boards (json-parse-buffer :object-type 'alist
                                                              :array-type 'list))))))))

(defun placa-fqbn-p (texto)
  "Não nil se TEXTO tem a forma de um FQBN (pacote:arquitetura:placa[:opções])."
  (and (stringp texto)
       (string-match-p "\\`[[:alnum:]_.-]+:[[:alnum:]_.-]+:[[:alnum:]_.-]+\\(:[^ \t\n]+\\)?\\'"
                       texto)))

(defun placa-nome (fqbn)
  "Nome da placa FQBN (sem as opções), ou o próprio FQBN se não achar."
  (let ((base (mapconcat #'identity (seq-take (split-string fqbn ":") 3) ":")))
    (or (cdr (assoc base (placa-lista))) fqbn)))

(defun placa-perguntar (prompt &optional pacote extras excluir)
  "Pergunta uma placa no minibuffer, com autocompletar (TAB).
As placas aparecem como \"Nome [FQBN]\". PACOTE, se dado, restringe às
placas cujo FQBN começa com ele; EXCLUIR omite as que começam com ele.
EXTRAS são nomes a mais (a tabela do AVR). Também aceita um FQBN digitado,
com opções (por exemplo esp32:esp32:esp32s3:PSRAM=opi).
Retorna o nome escolhido de EXTRAS ou o FQBN."
  (let* ((cands (append extras
                        (delq nil
                              (mapcar (lambda (p)
                                        (when (and (or (not pacote)
                                                       (string-prefix-p pacote (car p)))
                                                   (not (and excluir
                                                             (string-prefix-p excluir (car p)))))
                                          (format "%s [%s]" (cdr p) (car p))))
                                      (placa-lista)))))
         (r (string-trim (completing-read prompt cands))))
    (cond ((member r extras) r)
          ((string-match "\\[\\([^]]+\\)\\]\\'" r) (match-string 1 r))
          ((placa-fqbn-p r) r)
          (t (user-error "Placa desconhecida: %s" r)))))

(defun placa-do-comentario ()
  "FQBN indicado num comentário do buffer, como \"// placa: esp32:esp32:esp32\"."
  (save-excursion
    (save-restriction
      (widen)
      (goto-char (point-min))
      (let ((case-fold-search t))
        (when (re-search-forward
               (concat "^[ \t]*\\(?://+\\|/\\*+\\|\\*+\\)[ \t]*placa[ \t]*:[ \t]*"
                       "\\([[:alnum:]_.-]+:[[:alnum:]_.-]+:[^] \t\n*/]+\\)")
               nil t)
          (match-string-no-properties 1))))))

(defun placa-do-makefile (dir)
  "FQBN da variável PLACA do Makefile de DIR, se houver."
  (let ((mk (seq-find #'file-exists-p
                      (mapcar (lambda (f) (expand-file-name f dir))
                              '("GNUmakefile" "makefile" "Makefile")))))
    (when mk
      (with-temp-buffer
        (insert-file-contents mk)
        (when (re-search-forward
               "^[ \t]*PLACA[ \t]*[:?]?=[ \t]*[\"']?\\([^\"' \t\n#]+\\)" nil t)
          (let ((fqbn (match-string-no-properties 1)))
            (and (placa-fqbn-p fqbn) fqbn)))))))

(defun placa-dirs-bibliotecas (fqbn)
  "Diretórios de include das bibliotecas do core de FQBN e de ~/Arduino/libraries."
  (let* ((partes (split-string fqbn ":"))
         (hw (arduino--mais-recente
              (format "~/.arduino15/packages/%s/hardware/%s/*"
                      (nth 0 partes) (nth 1 partes)))))
    (append (and hw (arduino--dirs-bibliotecas (concat hw "/libraries")))
            (arduino--dirs-bibliotecas (expand-file-name "~/Arduino/libraries")))))


;;; Conversão dos argumentos do gcc da placa para o clang

;; Opções que o clang entende e que interessam ao autocompletar. As da
;; primeira lista recebem o valor no argumento seguinte (ou grudado).
(defvar placa--opcoes-com-valor
  '("-I" "-isystem" "-iprefix" "-iwithprefix" "-iwithprefixbefore"
    "-idirafter" "-include" "-D" "-U"))
;; Opções que vêm com o valor grudado (-I/caminho, -DMACRO=1, -std=gnu17):
(defvar placa--opcoes-grudadas '("-I" "-D" "-U" "-std="))

(defun placa--alvo (compilador)
  "Para o gcc COMPILADOR, retorna (ARGUMENTOS-DO-ALVO . PREFIXOS-DE-OPÇÕES-M).
Os prefixos dizem quais opções -m do gcc também servem para o clang."
  (let ((nome (file-name-nondirectory compilador)))
    (cond ((string-prefix-p "xtensa" nome)
           (cons '("--target=riscv32-unknown-elf"
                   "-U__riscv" "-U__riscv_xlen"
                   "-D__XTENSA__" "-D__xtensa__" "-D__XTENSA_EL__"
                   "-D__XTENSA_WINDOWED_ABI__")
                 nil))
          ((string-prefix-p "riscv32" nome)
           (cons '("--target=riscv32-unknown-elf") nil))
          ((string-prefix-p "avr" nome)
           (cons '("--target=avr") '("-mmcu=")))
          ((string-prefix-p "arm-none-eabi" nome)
           (cons '("--target=arm-none-eabi")
                 '("-mcpu=" "-mthumb" "-mfloat-abi=" "-mfpu=")))
          (t (cons nil nil)))))

(defun placa--includes-sistema (compilador lingua)
  "Diretórios de include do sistema do gcc COMPILADOR para LINGUA (\"c\"/\"c++\")."
  (with-temp-buffer
    (call-process compilador nil t nil "-E" "-v" "-x" lingua "/dev/null")
    (goto-char (point-min))
    (let (dirs)
      (when (search-forward "#include <...> search starts here:" nil t)
        (forward-line 1)
        (while (looking-at "^ \\(.*\\)$")
          (push (expand-file-name (match-string 1)) dirs)
          (forward-line 1)))
      (nreverse dirs))))

(defun placa--expandir-respostas (args)
  "Troca em ARGS cada @ARQUIVO pelos argumentos escritos nele."
  (seq-mapcat (lambda (a)
                (if (and (string-prefix-p "@" a) (file-readable-p (substring a 1)))
                    (split-string-shell-command
                     (with-temp-buffer
                       (insert-file-contents (substring a 1))
                       (buffer-string)))
                  (list a)))
              args))

(defun placa--filtrar (args prefixos-m)
  "Fica só com as opções de ARGS que interessam ao clang."
  (let (res)
    (while args
      (let ((a (pop args)))
        (cond ((member a placa--opcoes-com-valor)
               (when args (push a res) (push (pop args) res)))
              ((seq-some (lambda (p) (string-prefix-p p a))
                         (append placa--opcoes-grudadas prefixos-m))
               (push a res)))))
    (nreverse res)))

(defun placa--argumentos-entrada (entrada lingua)
  "Argumentos do clang a partir de uma ENTRADA do compile_commands.json."
  (let* ((args (alist-get 'arguments entrada))
         (compilador (car args))
         (alvo (placa--alvo compilador)))
    (append (car alvo)
            (if (equal lingua "c++") '("-nostdinc" "-nostdinc++") '("-nostdinc"))
            (seq-mapcat (lambda (d) (list "-isystem" d))
                        (placa--includes-sistema compilador lingua))
            (placa--filtrar (placa--expandir-respostas (cdr args)) (cdr alvo)))))

(defun placa--ler-banco (build)
  "Lê o compile_commands.json de BUILD e retorna o plist (:c ARGS :c++ ARGS)."
  (let* ((entradas (with-temp-buffer
                     (insert-file-contents (expand-file-name "compile_commands.json" build))
                     (json-parse-buffer :object-type 'alist :array-type 'list)))
         (arquivo (lambda (e) (alist-get 'file e)))
         (c (seq-find (lambda (e) (string-suffix-p ".c" (funcall arquivo e))) entradas))
         (c++ (or (seq-find (lambda (e) (string-suffix-p ".ino.cpp" (funcall arquivo e))) entradas)
                  (seq-find (lambda (e) (string-suffix-p ".cpp" (funcall arquivo e))) entradas))))
    (when c++
      (list :c (placa--argumentos-entrada (or c c++) (if c "c" "c++"))
            :c++ (placa--argumentos-entrada c++ "c++")))))


;;; Cache em disco

(defun placa--nome-arquivo (fqbn)
  (replace-regexp-in-string "[^[:alnum:]_.-]" "_" fqbn))

(defun placa--arquivo-cache (fqbn)
  (expand-file-name (concat (placa--nome-arquivo fqbn) ".eld") placa-diretorio-cache))

(defun placa--caminhos-existem-p (args)
  "Não nil se os diretórios citados em ARGS ainda existem (core não mudou)."
  (let ((ok t))
    (while (and ok args)
      (let ((a (pop args)))
        (cond ((and (member a '("-I" "-isystem" "-iprefix")) args)
               (setq ok (file-exists-p (pop args))))
              ((and (string-prefix-p "-I/" a))
               (setq ok (file-exists-p (substring a 2)))))))
    ok))

(defun placa--ler-cache (fqbn)
  (let ((arq (placa--arquivo-cache fqbn)))
    (when (file-readable-p arq)
      (let ((args (ignore-errors
                    (with-temp-buffer
                      (insert-file-contents arq)
                      (read (current-buffer))))))
        (when (and args
                   (placa--caminhos-existem-p (plist-get args :c))
                   (placa--caminhos-existem-p (plist-get args :c++)))
          args)))))

(defun placa--salvar-cache (fqbn args)
  (make-directory placa-diretorio-cache t)
  (with-temp-file (placa--arquivo-cache fqbn)
    (let ((print-length nil) (print-level nil))
      (prin1 args (current-buffer)))))


;;; Geração (em segundo plano) pelo arduino-cli

(defun placa--terminar (fqbn proc build saida)
  (let ((args (and (eq (process-exit-status proc) 0)
                   (ignore-errors (placa--ler-banco build)))))
    (if args
        (progn
          (puthash fqbn args placa--argumentos)
          (placa--salvar-cache fqbn args)
          (kill-buffer saida)
          (message "Autocompletar pronto para a placa %s" fqbn))
      (message "Não consegui os argumentos da placa %s (veja o buffer \"%s\")"
               fqbn (buffer-name saida)))
    (let ((funcoes (gethash fqbn placa--pendentes)))
      (remhash fqbn placa--pendentes)
      (dolist (f (reverse funcoes))
        (funcall f args)))))

(defun placa--gerar (fqbn)
  "Pede ao arduino-cli, em segundo plano, o compilation database de FQBN."
  (let* ((sketch (expand-file-name "sketch/sketch" placa-diretorio-cache))
         (ino (expand-file-name "sketch.ino" sketch))
         (build (expand-file-name (concat "build/" (placa--nome-arquivo fqbn))
                                  placa-diretorio-cache))
         (saida (get-buffer-create (format " *arduino-cli %s*" fqbn))))
    (make-directory sketch t)
    (unless (file-exists-p ino)
      (with-temp-file ino
        (insert "void setup() {}\nvoid loop() {}\n")))
    (with-current-buffer saida (erase-buffer))
    (make-process
     :name (format "arduino-cli-%s" fqbn)
     :buffer saida
     :noquery t
     :command (list placa-arduino-cli "compile" "-b" fqbn
                    "--only-compilation-database" "--build-path" build sketch)
     :sentinel (lambda (proc _evento)
                 (when (memq (process-status proc) '(exit signal))
                   (placa--terminar fqbn proc build saida))))))

(defun placa-com-argumentos (fqbn funcao)
  "Chama FUNCAO com os argumentos do clang da placa FQBN.
O argumento de FUNCAO é um plist (:c ARGS :c++ ARGS), ou nil se não for
possível obtê-los. A chamada é imediata se a placa já estiver no cache;
senão, acontece quando o arduino-cli terminar."
  (let ((args (or (gethash fqbn placa--argumentos)
                  (let ((a (placa--ler-cache fqbn)))
                    (when a (puthash fqbn a placa--argumentos))))))
    (cond (args (funcall funcao args))
          ((not (file-executable-p placa-arduino-cli))
           (message "arduino-cli não encontrado; sem autocompletar para %s" fqbn)
           (funcall funcao nil))
          ((gethash fqbn placa--pendentes)
           (push funcao (gethash fqbn placa--pendentes)))
          (t
           (puthash fqbn (list funcao) placa--pendentes)
           (message "Preparando o autocompletar para a placa %s (alguns segundos)..." fqbn)
           (placa--gerar fqbn)))))
