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
;; A placa padrão é o Arduino Uno. Para trocar de placa, use C-c b
;; (M-x arduino-escolher-placa): o Emacs pergunta a placa no minibuffer,
;; com autocompletar (TAB) dos nomes. A escolha vale para todos os .ino
;; abertos e para os que forem abertos depois, até fechar o Emacs.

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

;; Placa usada por padrão (precisa ser um dos nomes acima):
(setq arduino-placa "Arduino Uno")

(defun arduino-escolher-placa ()
  "Pergunta a placa Arduino e atualiza o autocompletar dos arquivos .ino."
  (interactive)
  (let ((placa (completing-read
                (format "Placa de desenvolvimento (atual: %s): " arduino-placa)
                arduino-placas nil t nil nil arduino-placa)))
    (setq arduino-placa placa)
    ;; Atualiza os buffers .ino já abertos:
    (dolist (buf (buffer-list))
      (with-current-buffer buf
        (when (and buffer-file-name
                   (string-match-p "\\.ino\\'" buffer-file-name))
          (setq-local company-clang-arguments (arduino-argumentos-clang)))))
    (force-mode-line-update t)
    (message "Placa ajustada para: %s (%s)"
             placa (nth 1 (assoc placa arduino-placas)))))

;; O atalho C-c b é redefinido em avr.el (comando ajustar-placa), que
;; chama esta função nos .ino e a escolha de microcontrolador no AVR-C:
(global-set-key (kbd "C-c b") 'arduino-escolher-placa)

;; Mostra a placa atual na mode line, só nos buffers .ino. Clicar no
;; nome da placa também abre a escolha de placa.
(defvar-local arduino--buffer-ino nil
  "Não nil nos buffers de arquivos .ino.")

(defvar arduino--mode-line-mapa
  (let ((mapa (make-sparse-keymap)))
    (define-key mapa [mode-line mouse-1] 'arduino-escolher-placa)
    mapa))

(add-to-list 'mode-line-misc-info
  '(:eval (when arduino--buffer-ino
            (propertize (format "[%s] " arduino-placa)
                        'face 'bold
                        'help-echo "Placa Arduino (clique ou C-c b para trocar)"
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

(defun arduino-argumentos-clang ()
  "Monta a lista de argumentos do clang para código Arduino/AVR."
  (let ((placa (assoc arduino-placa arduino-placas))
        (hw (arduino--mais-recente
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

;; Só para arquivos .ino (os demais arquivos C++ não são afetados).
;; Parênteses e indentação automáticos já são globais (ver c.el).
(add-hook 'c++-mode-hook
  (lambda ()
    (when (and buffer-file-name
               (string-match-p "\\.ino\\'" buffer-file-name))
      (c-set-style "k&r")
      (setq c-basic-offset 4)
      (arduino-realce-codigo)
      (setq arduino--buffer-ino t)
      (setq-local company-clang-arguments (arduino-argumentos-clang)))))
