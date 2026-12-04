;;-*- lexical-binding: t; -*-
;;----------------------------------------------------------;;
;; Imprime um buffer em PDF (C-c p colorido, C-c P em P&B)
;;----------------------------------------------------------;;
;; Retirado de: internet, mas não lembro de onde :^(
;; Ajustado depois:
;;   - O PostScript é gerado em A4. O padrão do ps-print é
;;     Carta (letter), e o ps2pdf convertia para A4: a página
;;     ficava 17 pt mais estreita (margem direita quase zero)
;;     e 50 pt mais baixa do que o texto esperava.
;;   - O PDF mantém a extensão original: arq.ino -> arq.ino.pdf
;;   - Versão em preto e branco: C-c P ou C-u C-c p.

;; Carregado já aqui para que as variáveis ps-* sejam dinâmicas
;; (special) no let abaixo; com lexical-binding, um let de uma
;; variável ainda não declarada seria léxico e não teria efeito.
(require 'ps-print)

(defun print-to-pdf (&optional preto-e-branco)
  "Imprime o buffer atual em PDF (A4), no mesmo diretório do arquivo.
O PDF recebe o nome do arquivo com \".pdf\" acrescentado (arq.ino ->
arq.ino.pdf). Com PRETO-E-BRANCO (ou prefixo C-u), não usa cores: a
sintaxe fica só em negrito/itálico e o cabeçalho sem fundo cinza."
  (interactive "P")
  (if (not buffer-file-name)
      (message "Este buffer não está associado a um arquivo.")
    (let* ((nome-arquivo buffer-file-name)
           (nome-arquivo-ps (concat nome-arquivo ".ps"))
           (pdf-target-name (concat nome-arquivo ".pdf"))
           (ps-paper-type 'a4)
           (ps-print-color-p (not preto-e-branco))
           (ps-header-frame-alist
            (if preto-e-branco
                (cons '(back-color . 1.0) ps-header-frame-alist)
              ps-header-frame-alist)))
      (ps-spool-buffer-with-faces)
      (with-current-buffer "*PostScript*"
        (write-region nil nil nome-arquivo-ps))
      (kill-buffer "*PostScript*")
      (shell-command (concat "ps2pdf14 -sPAPERSIZE=a4 "
                             (shell-quote-argument nome-arquivo-ps)
                             " " (shell-quote-argument pdf-target-name)))
      (delete-file nome-arquivo-ps)
      (message "Arquivo gravado em: %s%s" pdf-target-name
               (if preto-e-branco " (preto e branco)" "")))))

(defun print-to-pdf-pb ()
  "Imprime o buffer atual em PDF, em preto e branco."
  (interactive)
  (print-to-pdf t))

(global-set-key (kbd "C-c p") 'print-to-pdf)
(global-set-key (kbd "C-c P") 'print-to-pdf-pb)
