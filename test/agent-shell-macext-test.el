;;; agent-shell-macext-test.el --- Tests for agent-shell-macext  -*- lexical-binding: t; -*-

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'agent-shell-macext)

(ert-deftest agent-shell-macext-setup-remaps-viewport-yank ()
  "Set up the enhanced yank command in viewport edit buffers."
  (let ((shell-binding
         (lookup-key agent-shell-mode-map [remap yank]))
        (viewport-binding
         (lookup-key agent-shell-viewport-edit-mode-map [remap yank])))
    (unwind-protect
        (cl-letf (((symbol-function 'agent-shell-macext--setup-dnd)
                   #'ignore)
                  ((symbol-function 'agent-shell-macext--setup-notifications)
                   #'ignore))
          (agent-shell-macext-setup)
          (should
           (eq (lookup-key agent-shell-viewport-edit-mode-map [remap yank])
               #'agent-shell-macext-yank)))
      (define-key agent-shell-mode-map [remap yank] shell-binding)
      (define-key agent-shell-viewport-edit-mode-map [remap yank]
                  viewport-binding))))

(ert-deftest agent-shell-macext-handle-event-permission-request ()
  "Notify on `permission-request', including the tool title when present."
  (with-temp-buffer
    (rename-buffer "*agent-shell-perm-test*" t)
    (let ((agent-shell-macext-notifications t)
          (sent nil))
      (cl-letf (((symbol-function 'agent-shell-macext--should-notify-p)
                 (lambda (_) t))
                ((symbol-function 'agent-shell-macext--notify)
                 (lambda (title msg) (push (cons title msg) sent))))
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . permission-request)
           (:data . ((:tool-call . ((:title . "Run git status")))))))
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . permission-request)
           (:data . nil)))
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . permission-request)
           (:data . ((:tool-call . ((:title . "")))))))
        (should (equal (nreverse sent)
                       (list (cons (buffer-name) "Permission required: Run git status")
                             (cons (buffer-name) "Permission required")
                             (cons (buffer-name) "Permission required"))))))))

(ert-deftest agent-shell-macext-handle-event-elicitation-request ()
  "Notify on `elicitation-request', including the prompt message when present."
  (with-temp-buffer
    (rename-buffer "*agent-shell-test*" t)
    (let ((agent-shell-macext-notifications t)
          (sent nil))
      (cl-letf (((symbol-function 'agent-shell-macext--should-notify-p)
                 (lambda (_) t))
                ((symbol-function 'agent-shell-macext--notify)
                 (lambda (title msg) (push (cons title msg) sent))))
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . elicitation-request)
           (:data . ((:message . "Proceed with deploy?")))))
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . elicitation-request)
           (:data . nil)))
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . elicitation-request)
           (:data . ((:message . "")))))
        (should (equal (nreverse sent)
                       (list (cons (buffer-name) "Answer required: Proceed with deploy?")
                             (cons (buffer-name) "Answer required")
                             (cons (buffer-name) "Answer required"))))))))

(ert-deftest agent-shell-macext-handle-event-idle ()
  "Notify on `idle' by default with symmetric permission/elicitation details."
  (with-temp-buffer
    (rename-buffer "*agent-shell-idle-test*" t)
    (let ((agent-shell-macext-notifications t)
          (sent nil))
      (cl-letf (((symbol-function 'agent-shell-macext--should-notify-p)
                 (lambda (_) t))
                ((symbol-function 'agent-shell-macext--notify)
                 (lambda (title msg) (push (cons title msg) sent))))
        ;; Enabled by default across all idle trigger kinds, with and without detail.
        (should agent-shell-macext-notify-idle)
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . idle)
           (:data . ((:idle-event . permission-request)
                     (:tool-call . ((:title . "Run git status")))))))
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . idle)
           (:data . ((:idle-event . permission-request)))))
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . idle)
           (:data . ((:idle-event . elicitation-request)
                     (:message . "Proceed with deploy?")))))
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . idle)
           (:data . ((:idle-event . elicitation-request)))))
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . idle)
           (:data . ((:idle-event . turn-complete)))))
        (should (equal (nreverse sent)
                       (list (cons (buffer-name) "Still waiting for permission: Run git status")
                             (cons (buffer-name) "Still waiting for permission")
                             (cons (buffer-name) "Still waiting for an answer: Proceed with deploy?")
                             (cons (buffer-name) "Still waiting for an answer")
                             (cons (buffer-name) "Waiting for input"))))
        ;; Can be disabled buffer-locally.
        (setq sent nil)
        (setq-local agent-shell-macext-notify-idle nil)
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . idle)
           (:data . ((:idle-event . permission-request)))))
        (agent-shell-macext--handle-event
         (current-buffer)
         '((:event . idle)
           (:data . ((:idle-event . elicitation-request)))))
        (should-not sent)))))

(provide 'agent-shell-macext-test)

;;; agent-shell-macext-test.el ends here
