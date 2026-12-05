;;-*- lexical-binding: t; -*-
;;----------------------------------------------------------;;
;; Cabeçalhos para o histórico de trabalho com o Claude
;; (C-c a: ABRANTES; C-c c: CLAUDE), em qualquer buffer
;;----------------------------------------------------------;;

;; Resultado (timestamp ISO 8601 com o fuso horário):
;;   ABRANTES (2026-12-05T00:47:11-03:00)
;;   ====================================
;; O sublinhado tem o mesmo comprimento do nome com a data.

(defun historico-inserir-cabecalho (nome)
  "Insere NOME com o timestamp ISO 8601 atual, sublinhado com `='.
Se o cursor não estiver no início de uma linha, começa numa linha nova.
O cursor fica na linha seguinte ao sublinhado."
  (let ((titulo (concat nome " ("
                        (format-time-string "%FT%T%:z")
                        ")")))
    (unless (bolp)
      (insert "\n"))
    (insert titulo "\n"
            (make-string (length titulo) ?=) "\n")))

(defun historico-abrantes ()
  "Insere o cabeçalho ABRANTES com o timestamp atual."
  (interactive)
  (historico-inserir-cabecalho "ABRANTES"))

(defun historico-claude ()
  "Insere o cabeçalho CLAUDE com o timestamp atual."
  (interactive)
  (historico-inserir-cabecalho "CLAUDE"))

(global-set-key (kbd "C-c a") 'historico-abrantes)
(global-set-key (kbd "C-c c") 'historico-claude)
