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
;; A placa padrão é o Arduino Uno (ATmega328P). Para outra placa AVR,
;; altere as três variáveis abaixo. Por exemplo, para o Mega 2560:
;;     "atmega2560", "__AVR_ATmega2560__", "mega"

(setq arduino-mcu         "atmega328p"
      arduino-mcu-macro   "__AVR_ATmega328P__"
      arduino-variante    "standard")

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
  (let ((hw (arduino--mais-recente
             "~/.arduino15/packages/arduino/hardware/avr/*"))
        (gcc (arduino--mais-recente
              "~/.arduino15/packages/arduino/tools/avr-gcc/*")))
    (append
     (list "--target=avr"
           (concat "-mmcu=" arduino-mcu)
           (concat "-D" arduino-mcu-macro)
           "-DF_CPU=16000000L" "-DARDUINO=10819"
           "-DARDUINO_ARCH_AVR")
     (when hw
       (list (concat "-I" hw "/cores/arduino")
             (concat "-I" hw "/variants/" arduino-variante)))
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
      (setq-local company-clang-arguments (arduino-argumentos-clang)))))
