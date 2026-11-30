;;-*- lexical-binding: t; -*-
;;----------------------------------------------------------;;
;; Autocompletar (company-clang) para C do ESP32 (ESP-IDF, sem Arduino)
;;----------------------------------------------------------;;
;; Um arquivo .c ou .h é tratado como C do ESP32 se:
;;   a) tiver um comentário com o FQBN de uma placa ESP32:
;;        // placa: esp32:esp32:esp32
;;   b) estiver numa pasta com um Makefile cuja variável PLACA é uma
;;      placa ESP32:   PLACA := "esp32:esp32:esp32"
;;   c) tiver um #include de freertos/..., esp_... ou driver/... (por
;;      exemplo <freertos/FreeRTOS.h>, "esp_log.h" ou <driver/gpio.h>),
;;      desde que não seja AVR-C (ver avr.el).
;; Os casos a) e b) têm prioridade sobre o AVR-C. Os demais arquivos C
;; continuam como C comum.
;;
;; A placa é escolhida nesta ordem:
;;   1) a escolhida com C-c b no próprio buffer (só placas ESP32);
;;   2) o comentário "placa:" do código;
;;   3) a variável PLACA do Makefile da pasta;
;;   4) a placa padrão, esp32-placa-padrao (abaixo).
;; Os cabeçalhos (ESP-IDF, FreeRTOS etc.) são os que vêm com o core esp32
;; do arduino-cli; o ESP-IDF não precisa estar instalado. Os argumentos
;; do clang vêm do arduino-cli (ver placas.el): na primeira vez que uma
;; placa é usada numa máquina, leva alguns segundos (a mode line mostra
;; "..." enquanto isso).
;;
;; A detecção é feita ao abrir o arquivo e refeita a cada vez que ele é
;; salvo.

;; Placa usada quando não há C-c b, comentário nem Makefile:
(setq esp32-placa-padrao "esp32:esp32:esp32")

(defvar-local esp32--buffer-esp32 nil
  "Não nil nos buffers de C do ESP32.")
(defvar-local esp32--placa nil
  "FQBN da placa do buffer.")
(defvar-local esp32--placa-nome nil
  "Nome da placa do buffer, para a mode line.")
(defvar-local esp32--placa-origem nil
  "De onde veio a placa: \"C-c b\", \"comentário\", \"Makefile\" ou \"padrão\".")
(defvar-local esp32--placa-manual nil
  "Placa escolhida com C-c b neste buffer (tem prioridade).")
(defvar-local esp32--argumentos-de nil
  "Placa para a qual o autocompletar do buffer foi ajustado.")
(defvar-local esp32--preparando nil
  "Não nil enquanto o arduino-cli prepara os argumentos da placa.")

(defun esp32--fqbn-esp32 (fqbn)
  "Retorna FQBN se ele for de uma placa ESP32; senão, nil."
  (and fqbn (string-prefix-p "esp32:" fqbn) fqbn))

(defun esp32--tem-include-esp-p ()
  "Não nil se o buffer inclui cabeçalhos do ESP-IDF (freertos/, esp_, driver/)."
  (save-excursion
    (save-restriction
      (widen)
      (goto-char (point-min))
      (re-search-forward
       "^[ \t]*#[ \t]*include[ \t]*[<\"]\\(?:freertos/\\|esp_\\|driver/\\)" nil t))))

(defun esp32-configurar-buffer ()
  "Detecta se o buffer é C do ESP32 e ajusta o autocompletar do clang."
  (when buffer-file-name
    (let* ((dir (file-name-directory buffer-file-name))
           (comentario (esp32--fqbn-esp32 (placa-do-comentario)))
           (makefile (and (not comentario)
                          (esp32--fqbn-esp32 (placa-do-makefile dir))))
           (esp (or esp32--placa-manual comentario makefile
                    (and (not avr--buffer-avr) (esp32--tem-include-esp-p)))))
      (if (not esp)
          ;; Não é (ou deixou de ser) ESP32:
          (when esp32--buffer-esp32
            (setq esp32--buffer-esp32 nil
                  esp32--argumentos-de nil
                  esp32--preparando nil)
            (unless avr--buffer-avr
              (kill-local-variable 'company-clang-arguments)))
        ;; ESP32 indicado no comentário ou no Makefile vence o AVR-C (o
        ;; avr.el, que roda antes, pode ter ajustado o buffer para AVR):
        (when avr--buffer-avr
          (setq avr--buffer-avr nil
                esp32--argumentos-de nil))
        (setq esp32--buffer-esp32 t)
        (cond (esp32--placa-manual (setq esp32--placa esp32--placa-manual
                                         esp32--placa-origem "C-c b"))
              (comentario          (setq esp32--placa comentario
                                         esp32--placa-origem "comentário"))
              (makefile            (setq esp32--placa makefile
                                         esp32--placa-origem "Makefile"))
              (t                   (setq esp32--placa esp32-placa-padrao
                                         esp32--placa-origem "padrão")))
        (setq esp32--placa-nome (placa-nome esp32--placa))
        (unless (equal esp32--argumentos-de esp32--placa)
          (setq esp32--argumentos-de esp32--placa
                esp32--preparando t)
          (kill-local-variable 'company-clang-arguments)
          (let ((buf (current-buffer))
                (fqbn esp32--placa))
            (placa-com-argumentos
             fqbn
             (lambda (args)
               (when (buffer-live-p buf)
                 (with-current-buffer buf
                   (when (and esp32--buffer-esp32 (equal esp32--placa fqbn))
                     (setq esp32--preparando nil)
                     (if (not args)
                         (setq esp32--argumentos-de nil) ; tenta de novo ao salvar
                       (setq-local company-clang-arguments
                                   (append (plist-get args :c)
                                           (list (concat "-I" dir)))))
                     (force-mode-line-update)))))))))
      (force-mode-line-update))))

(defun esp32-escolher-placa ()
  "Pergunta a placa ESP32 do buffer atual (com autocompletar)."
  (interactive)
  (let ((placa (placa-perguntar
                (format "Placa ESP32 (atual: %s, via %s): "
                        (or esp32--placa-nome esp32-placa-padrao)
                        (or esp32--placa-origem "padrão"))
                "esp32:")))
    (unless (esp32--fqbn-esp32 placa)
      (user-error "Não é uma placa ESP32: %s" placa))
    (setq esp32--placa-manual placa)
    (esp32-configurar-buffer)
    (message "Placa deste buffer ajustada para: %s" esp32--placa-nome)))

;; Roda depois da detecção de AVR-C (profundidade 90 nos ganchos), para
;; poder ter prioridade sobre ela quando houver comentário ou Makefile.
(add-hook 'c-mode-hook
  (lambda ()
    (esp32-configurar-buffer)
    (add-hook 'after-save-hook #'esp32-configurar-buffer 90 t))
  90)

;; Mostra a placa na mode line, só nos buffers de C do ESP32.
(defvar esp32--mode-line-mapa
  (let ((mapa (make-sparse-keymap)))
    (define-key mapa [mode-line mouse-1] 'esp32-escolher-placa)
    mapa))

(add-to-list 'mode-line-misc-info
  '(:eval (when esp32--buffer-esp32
            (propertize (format "[%s%s] " esp32--placa-nome
                                (if esp32--preparando " ..." ""))
                        'face 'bold
                        'help-echo (format "Placa %s (via %s); clique ou C-c b para trocar"
                                           esp32--placa esp32--placa-origem)
                        'mouse-face 'mode-line-highlight
                        'local-map esp32--mode-line-mapa))))
