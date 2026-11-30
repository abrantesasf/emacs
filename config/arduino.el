;;-*- lexical-binding: t; -*-
;;----------------------------------------------------------;;
;; Configurações para o Arduino
;;----------------------------------------------------------;;

(add-to-list 'auto-mode-alist '("\\.ino\\'" . c++-mode))

(load "arduino_highlighting_code.el")


;;----------------------------------------------------------;;
;; Autocompletar (company-clang) para Arduino e AVR-C
;;----------------------------------------------------------;;
;; O company-clang chama o clang para completar o código, mas o clang
;; precisa saber que o código é para o AVR e onde estão os cabeçalhos
;; do Arduino (Arduino.h etc.) e da avr-libc (avr/io.h etc.). Os caminhos
;; vêm do que o arduino-cli instalou em ~/.arduino15, sempre usando a
;; versão mais recente instalada (assim uma atualização do core não
;; quebra a configuração).
;;
;; A placa de cada .ino é escolhida nesta ordem:
;;   1) a escolhida com C-c b (M-x arduino-escolher-placa) no próprio
;;      buffer: o Emacs pergunta a placa no minibuffer, com autocompletar
;;      (TAB) dos nomes; vale só para aquele buffer;
;;   2) um comentário no código com o FQBN:  // placa: esp32:esp32:esp32
;;   3) a variável PLACA do Makefile da pasta (PLACA := "esp32:esp32:esp32");
;;   4) a placa padrão, arduino-placa (Arduino Uno). C-c b fora de um .ino
;;      troca essa placa padrão.
;; As placas AVR da tabela abaixo usam argumentos montados aqui mesmo
;; (instantâneo). As demais (ESP32 etc., qualquer FQBN do arduino-cli)
;; usam os argumentos que o arduino-cli informa (ver placas.el).

;; Placas AVR disponíveis (dados do boards.txt do core arduino:avr).
;; Cada item: (NOME MICROCONTROLADOR VARIANTE MACRO-DA-PLACA)
;;   - MICROCONTROLADOR: vai para o -mmcu (o clang define sozinho a
;;     macro do chip, como __AVR_ATmega328P__, usada pela avr/io.h);
;;   - VARIANTE: pasta em variants/ do core (pinos da placa);
;;   - MACRO-DA-PLACA: vira -DARDUINO_<MACRO>, como faz a IDE.
;; Para incluir outra placa, basta acrescentar uma linha.
(setq arduino-placas
  '(("Arduino Uno"                      "atmega328p" "standard"          "AVR_UNO")
    ("Arduino Uno WiFi"                 "atmega328p" "standard"          "AVR_UNO_WIFI_DEV_ED")
    ("Arduino Nano"                     "atmega328p" "eightanaloginputs" "AVR_NANO")
    ("Arduino Nano (ATmega168)"         "atmega168"  "eightanaloginputs" "AVR_NANO")
    ("Arduino Mega 2560"                "atmega2560" "mega"              "AVR_MEGA2560")
    ("Arduino Mega (ATmega1280)"        "atmega1280" "mega"              "AVR_MEGA")
    ("Arduino Leonardo"                 "atmega32u4" "leonardo"          "AVR_LEONARDO")
    ("Arduino Micro"                    "atmega32u4" "micro"             "AVR_MICRO")
    ("Arduino Esplora"                  "atmega32u4" "leonardo"          "AVR_ESPLORA")
    ("Arduino Yún"                      "atmega32u4" "yun"               "AVR_YUN")
    ("Arduino Pro / Pro Mini"           "atmega328p" "eightanaloginputs" "AVR_PRO")
    ("Arduino Pro / Pro Mini (ATmega168)" "atmega168" "eightanaloginputs" "AVR_PRO")
    ("Arduino Mini"                     "atmega328p" "eightanaloginputs" "AVR_MINI")
    ("Arduino Ethernet"                 "atmega328p" "ethernet"          "AVR_ETHERNET")
    ("Arduino Fio"                      "atmega328p" "eightanaloginputs" "AVR_FIO")
    ("Arduino Duemilanove / Diecimila"  "atmega328p" "standard"          "AVR_DUEMILANOVE")
    ("LilyPad Arduino"                  "atmega328p" "standard"          "AVR_LILYPAD")
    ("Arduino Gemma"                    "attiny85"   "gemma"             "AVR_GEMMA")
    ("Adafruit Circuit Playground"      "atmega32u4" "circuitplay32u4"   "AVR_CIRCUITPLAY")))

;; Placa padrão dos .ino (um dos nomes acima ou um FQBN do arduino-cli):
(setq arduino-placa "Arduino Uno")

(defvar-local arduino--buffer-ino nil
  "Não nil nos buffers de arquivos .ino.")
(defvar-local arduino--placa nil
  "Placa do buffer: um nome da tabela arduino-placas ou um FQBN.")
(defvar-local arduino--placa-nome nil
  "Nome da placa do buffer, para a mode line.")
(defvar-local arduino--placa-origem nil
  "De onde veio a placa: \"C-c b\", \"comentário\", \"Makefile\" ou \"padrão\".")
(defvar-local arduino--placa-manual nil
  "Placa escolhida com C-c b neste buffer (tem prioridade).")
(defvar-local arduino--argumentos-de nil
  "Placa para a qual o autocompletar do buffer foi ajustado.")
(defvar-local arduino--preparando nil
  "Não nil enquanto o arduino-cli prepara os argumentos da placa.")

(defun arduino-escolher-placa ()
  "Pergunta a placa do .ino atual (ou, fora de um .ino, a placa padrão)."
  (interactive)
  (let ((placa (placa-perguntar
                (format "Placa de desenvolvimento (atual: %s): "
                        (or arduino--placa-nome arduino-placa))
                nil
                (mapcar #'car arduino-placas)
                "arduino:avr:")))
    (if arduino--buffer-ino
        (progn
          (setq arduino--placa-manual placa)
          (arduino-configurar-buffer)
          (message "Placa deste buffer ajustada para: %s" arduino--placa-nome))
      (setq arduino-placa placa)
      (message "Placa padrão dos .ino ajustada para: %s" placa))))

;; O atalho C-c b é redefinido em avr.el (comando ajustar-placa), que
;; chama esta função nos .ino e a escolha de microcontrolador no AVR-C:
(global-set-key (kbd "C-c b") 'arduino-escolher-placa)

;; Mostra a placa atual na mode line, só nos buffers .ino. Clicar no
;; nome da placa também abre a escolha de placa.
(defvar arduino--mode-line-mapa
  (let ((mapa (make-sparse-keymap)))
    (define-key mapa [mode-line mouse-1] 'arduino-escolher-placa)
    mapa))

(add-to-list 'mode-line-misc-info
  '(:eval (when arduino--buffer-ino
            (propertize (format "[%s%s] " arduino--placa-nome
                                (if arduino--preparando " ..." ""))
                        'face 'bold
                        'help-echo (format "Placa %s (via %s); clique ou C-c b para trocar"
                                           arduino--placa arduino--placa-origem)
                        'mouse-face 'mode-line-highlight
                        'local-map arduino--mode-line-mapa))))

(defun arduino--mais-recente (padrao)
  "Retorna o diretório mais recente (pela versão) que casa com PADRAO."
  (car (last (sort (file-expand-wildcards (expand-file-name padrao))
                   #'string-version-lessp))))

(defun arduino--dirs-bibliotecas (dir)
  "Lista os diretórios de include das bibliotecas dentro de DIR.
Cada biblioteca usa a subpasta src/ (formato novo) ou a própria pasta."
  (when (file-directory-p dir)
    (mapcar (lambda (lib)
              (let ((src (expand-file-name "src" lib)))
                (if (file-directory-p src) src lib)))
            (seq-filter #'file-directory-p
                        (directory-files dir t "\\`[^.]")))))

(defun arduino-argumentos-clang (placa)
  "Argumentos do clang para PLACA, um item da tabela arduino-placas."
  (let ((hw (arduino--mais-recente
             "~/.arduino15/packages/arduino/hardware/avr/*"))
        (gcc (arduino--mais-recente
              "~/.arduino15/packages/arduino/tools/avr-gcc/*")))
    (append
     (list "--target=avr"
           (concat "-mmcu=" (nth 1 placa))
           (concat "-DARDUINO_" (nth 3 placa))
           "-DF_CPU=16000000L" "-DARDUINO=10819"
           "-DARDUINO_ARCH_AVR")
     (when hw
       (list (concat "-I" hw "/cores/arduino")
             (concat "-I" hw "/variants/" (nth 2 placa))))
     ;; avr-libc do arduino-cli (ou a do sistema, se não houver):
     (list "-isystem" (if gcc (concat gcc "/avr/include") "/usr/lib/avr/include"))
     (mapcar (lambda (d) (concat "-I" d))
             (append (and hw (arduino--dirs-bibliotecas (concat hw "/libraries")))
                     (arduino--dirs-bibliotecas "~/Arduino/libraries")))
     ;; Como a IDE, inclui o Arduino.h automaticamente em todo .ino:
     (list "-include" "Arduino.h"))))

(defun arduino-configurar-buffer ()
  "Descobre a placa do .ino atual e ajusta o autocompletar do clang."
  (let* ((dir (file-name-directory buffer-file-name))
         (comentario (placa-do-comentario))
         (makefile (and (not comentario) (placa-do-makefile dir))))
    (cond (arduino--placa-manual (setq arduino--placa arduino--placa-manual
                                       arduino--placa-origem "C-c b"))
          (comentario            (setq arduino--placa comentario
                                       arduino--placa-origem "comentário"))
          (makefile              (setq arduino--placa makefile
                                       arduino--placa-origem "Makefile"))
          (t                     (setq arduino--placa arduino-placa
                                       arduino--placa-origem "padrão")))
    (let ((tabela (assoc arduino--placa arduino-placas)))
      (setq arduino--placa-nome (if tabela arduino--placa (placa-nome arduino--placa)))
      (unless (equal arduino--argumentos-de arduino--placa)
        (setq arduino--argumentos-de arduino--placa)
        (if tabela
            (setq-local company-clang-arguments (arduino-argumentos-clang tabela))
          ;; Placa do arduino-cli (ESP32 etc.): os argumentos podem demorar.
          (kill-local-variable 'company-clang-arguments)
          (setq arduino--preparando t)
          (let ((buf (current-buffer))
                (fqbn arduino--placa))
            (placa-com-argumentos
             fqbn
             (lambda (args)
               (when (buffer-live-p buf)
                 (with-current-buffer buf
                   (when (equal arduino--placa fqbn)
                     (setq arduino--preparando nil)
                     (if (not args)
                         (setq arduino--argumentos-de nil) ; tenta de novo ao salvar
                       (setq-local company-clang-arguments
                                   (append (plist-get args :c++)
                                           (list (concat "-I" dir))
                                           (mapcar (lambda (d) (concat "-I" d))
                                                   (placa-dirs-bibliotecas fqbn))
                                           ;; Como a IDE, inclui o Arduino.h:
                                           (list "-include" "Arduino.h"))))
                     (force-mode-line-update))))))))))
    (force-mode-line-update)))

;; Só para arquivos .ino (os demais arquivos C++ não são afetados).
;; Parênteses e indentação automáticos já são globais (ver c.el).
;; A placa é verificada de novo a cada vez que o arquivo é salvo (por
;; exemplo, depois de escrever o comentário "// placa: ...").
(add-hook 'c++-mode-hook
  (lambda ()
    (when (and buffer-file-name
               (string-match-p "\\.ino\\'" buffer-file-name))
      (c-set-style "k&r")
      (setq c-basic-offset 4)
      (arduino-realce-codigo)
      (setq arduino--buffer-ino t)
      (arduino-configurar-buffer)
      (add-hook 'after-save-hook #'arduino-configurar-buffer nil t))))
