;;-*- lexical-binding: t; -*-
;;----------------------------------------------------------;;
;; Autocompletar (company-clang) para AVR-C puro (sem Arduino)
;;----------------------------------------------------------;;
;; Um arquivo .c ou .h é tratado como AVR-C se:
;;   a) tiver um "#include <avr/...>" (por exemplo, <avr/io.h>); ou
;;   b) estiver numa pasta com um Makefile que define a variável MCU.
;; Os demais arquivos C continuam como C comum, sem as palavras do AVR.
;;
;; O microcontrolador é escolhido nesta ordem:
;;   1) o que for escolhido com C-c b no próprio buffer;
;;   2) a variável MCU do Makefile da pasta;
;;   3) o padrão definido em avr-mcu-padrao (abaixo).
;; Do Makefile também são aproveitados F_CPU e os -I/-D de CPPFLAGS e
;; CFLAGS (por exemplo, o -I$(LIBDIR) dos projetos do "AVR Programming").
;; Os valores são pedidos ao próprio make (sem compilar nada), por isso
;; variáveis como $(LIBDIR) e "?=" funcionam.
;;
;; A detecção é feita ao abrir o arquivo e refeita a cada vez que ele é
;; salvo (assim, um arquivo novo passa a ser AVR-C quando você incluir
;; o <avr/io.h> e salvar).

;; Microcontrolador e frequência quando não há Makefile com MCU/F_CPU:
(setq avr-mcu-padrao  "atmega328p"
      avr-fcpu-padrao "16000000UL")

(defvar-local avr--buffer-avr nil
  "Não nil nos buffers de AVR-C puro.")
(defvar-local avr--mcu nil
  "Microcontrolador em uso no buffer.")
(defvar-local avr--mcu-origem nil
  "De onde veio o microcontrolador: \"C-c b\", \"Makefile\" ou \"padrão\".")
(defvar-local avr--mcu-manual nil
  "Microcontrolador escolhido com C-c b neste buffer (tem prioridade).")

(defvar avr--include-cache nil)
(defvar avr--mcus-cache nil)

(defun avr--diretorio-include ()
  "Diretório da avr-libc usada pelo avr-gcc do PATH (o mesmo dos Makefiles)."
  (or avr--include-cache
      (setq avr--include-cache
            (or (when (executable-find "avr-gcc")
                  (with-temp-buffer
                    (call-process "avr-gcc" nil t nil "-E" "-v" "-x" "c" "/dev/null")
                    (goto-char (point-min))
                    (when (re-search-forward "^ \\(.*/avr/include\\)$" nil t)
                      (expand-file-name (match-string 1)))))
                "/usr/lib/avr/include"))))

(defun avr--lista-mcus ()
  "Microcontroladores AVR que o clang conhece (para o autocompletar do C-c b)."
  (or avr--mcus-cache
      (setq avr--mcus-cache
            (with-temp-buffer
              (call-process "clang" nil t nil "--target=avr" "-print-supported-cpus")
              (goto-char (point-min))
              (let (lista)
                (while (re-search-forward "^[ \t]+\\(at[a-z0-9]+\\)[ \t]*$" nil t)
                  (push (match-string 1) lista))
                (nreverse lista))))))

(defun avr--makefile (dir)
  "Retorna o Makefile de DIR, se houver."
  (seq-find #'file-exists-p
            (mapcar (lambda (f) (expand-file-name f dir))
                    '("GNUmakefile" "makefile" "Makefile"))))

(defun avr--makefile-define-mcu-p (makefile)
  "Não nil se o texto de MAKEFILE define a variável MCU."
  (with-temp-buffer
    (insert-file-contents makefile)
    (re-search-forward "^[ \t]*MCU[ \t]*[:?]?=" nil t)))

(defun avr--variaveis-make (dir)
  "Pede ao make, em DIR, os valores de MCU, F_CPU, CPPFLAGS e CFLAGS.
Retorna uma lista (MCU F_CPU FLAGS), com strings vazias para o que faltar,
ou nil se o make falhar."
  (let ((default-directory (file-name-as-directory dir)))
    (with-temp-buffer
      (when (eq 0 (call-process "make" nil '(t nil) nil
                                "-s" "--no-print-directory"
                                "--eval=emacs-var-%: ; @echo \"$($*)\""
                                "emacs-var-MCU" "emacs-var-F_CPU"
                                "emacs-var-CPPFLAGS" "emacs-var-CFLAGS"))
        (let ((linhas (split-string (buffer-string) "\n")))
          (list (string-trim (or (nth 0 linhas) ""))
                (string-trim (or (nth 1 linhas) ""))
                (concat (or (nth 2 linhas) "") " " (or (nth 3 linhas) ""))))))))

(defun avr--flags-uteis (flags dir)
  "Separa de FLAGS só os -I (com caminho absoluto, a partir de DIR) e os -D."
  (let (res)
    (dolist (f (split-string flags))
      (cond ((string-prefix-p "-I" f)
             (push (concat "-I" (expand-file-name (substring f 2) dir)) res))
            ((string-prefix-p "-D" f)
             (push f res))))
    (nreverse res)))

(defun avr--tem-include-avr-p ()
  "Não nil se o buffer tem um #include <avr/...>."
  (save-excursion
    (goto-char (point-min))
    (re-search-forward "^[ \t]*#[ \t]*include[ \t]*<avr/" nil t)))

(defun avr-configurar-buffer ()
  "Detecta se o buffer é AVR-C e ajusta o autocompletar do clang."
  (when buffer-file-name
    (let* ((dir (file-name-directory buffer-file-name))
           (makefile (avr--makefile dir))
           (make-mcu-p (and makefile (avr--makefile-define-mcu-p makefile))))
      (if (not (or (avr--tem-include-avr-p) make-mcu-p avr--mcu-manual))
          ;; C comum: tira o que tiver sido ajustado antes.
          (when avr--buffer-avr
            (setq avr--buffer-avr nil)
            (kill-local-variable 'company-clang-arguments))
        (let* ((vars (and make-mcu-p (avr--variaveis-make dir)))
               (mcu-make (and vars (not (string-empty-p (nth 0 vars))) (nth 0 vars)))
               (fcpu-make (and vars (not (string-empty-p (nth 1 vars))) (nth 1 vars)))
               (flags (and vars (avr--flags-uteis (nth 2 vars) dir))))
          (cond (avr--mcu-manual (setq avr--mcu avr--mcu-manual
                                       avr--mcu-origem "C-c b"))
                (mcu-make        (setq avr--mcu mcu-make
                                       avr--mcu-origem "Makefile"))
                (t               (setq avr--mcu avr-mcu-padrao
                                       avr--mcu-origem "padrão")))
          (setq avr--buffer-avr t)
          (setq-local company-clang-arguments
                      (append
                       (list "--target=avr" (concat "-mmcu=" avr--mcu)
                             ;; Só a avr-libc, sem os cabeçalhos do PC (/usr/include):
                             "-nostdlibinc" "-isystem" (avr--diretorio-include)
                             (concat "-I" dir))
                       (unless (seq-find (lambda (f) (string-prefix-p "-DF_CPU=" f)) flags)
                         (list (concat "-DF_CPU=" (or fcpu-make avr-fcpu-padrao))))
                       flags))))
      (force-mode-line-update))))

(defun avr-escolher-mcu ()
  "Pergunta o microcontrolador AVR do buffer atual (com autocompletar)."
  (interactive)
  (let ((mcu (completing-read
              (format "Microcontrolador AVR (atual: %s, via %s): "
                      (or avr--mcu avr-mcu-padrao) (or avr--mcu-origem "padrão"))
              (avr--lista-mcus) nil t nil nil (or avr--mcu avr-mcu-padrao))))
    (setq avr--mcu-manual mcu)
    (avr-configurar-buffer)
    (message "Microcontrolador deste buffer ajustado para: %s" mcu)))

;; C-c b: em AVR-C pergunta o microcontrolador; em C do ESP32, a placa
;; ESP32 (ver esp32.el); nos .ino (e nos demais buffers), a placa
;; Arduino (ver arduino.el).
(defun ajustar-placa ()
  "Ajusta a placa ou o microcontrolador do buffer."
  (interactive)
  (cond ((bound-and-true-p esp32--buffer-esp32) (esp32-escolher-placa))
        (avr--buffer-avr (avr-escolher-mcu))
        (t (arduino-escolher-placa))))

(global-set-key (kbd "C-c b") 'ajustar-placa)

(add-hook 'c-mode-hook
  (lambda ()
    (avr-configurar-buffer)
    (add-hook 'after-save-hook #'avr-configurar-buffer nil t)))

;; Mostra o microcontrolador na mode line, só nos buffers de AVR-C.
(defvar avr--mode-line-mapa
  (let ((mapa (make-sparse-keymap)))
    (define-key mapa [mode-line mouse-1] 'avr-escolher-mcu)
    mapa))

(add-to-list 'mode-line-misc-info
  '(:eval (when avr--buffer-avr
            (propertize (format "[AVR %s] " avr--mcu)
                        'face 'bold
                        'help-echo (format "Microcontrolador (via %s); clique ou C-c b para trocar"
                                           avr--mcu-origem)
                        'mouse-face 'mode-line-highlight
                        'local-map avr--mode-line-mapa))))
