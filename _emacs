;; -*- lexical-binding: t; -*-

;; =========================================================
;; 0. SPEED
;; =========================================================
;; no garbage collection while starting up, normal limit afterwards
(setq gc-cons-threshold most-positive-fixnum)
(add-hook 'emacs-startup-hook
          (lambda () (setq gc-cons-threshold (* 64 1024 1024))))

(setq read-process-output-max (* 1024 1024)
      inhibit-compacting-font-caches t
      fast-but-imprecise-scrolling t
      bidi-inhibit-bpa t
      frame-inhibit-implied-resize t      ; no resize flicker at startup
      frame-resize-pixelwise t
      w32-get-true-file-attributes nil    ; big Windows file-access speedup
      w32-use-native-image-API t
      w32-pipe-read-delay 0
      process-adaptive-read-buffering nil
      redisplay-skip-fontification-on-input t
      jit-lock-defer-time 0.02
      jit-lock-stealth-time nil)
(setq-default bidi-display-reordering nil
              bidi-paragraph-direction 'left-to-right
              cursor-in-non-selected-windows nil)

;; scrolling: move line by line instead of re-centering the cursor
(setq scroll-conservatively 101
      scroll-margin 0
      auto-window-vscroll nil)

;; file on which emacs writes itself when changes are made through 'customize-option'
(setq custom-file "~/.emacs.custom.el")
(load custom-file t)

(setq default-directory "C:/Users/sol/"
      command-line-default-directory "C:/Users/sol/")

;; =========================================================
;; 1. LOOK AND FEEL
;; =========================================================
;; if the font feels slow, try Consolas-13 to compare
(add-to-list 'default-frame-alist '(font . "Iosevka NFM-15"))
(add-to-list 'default-frame-alist '(fullscreen . maximized))
(add-to-list 'default-frame-alist '(menu-bar-lines . 0))
(add-to-list 'default-frame-alist '(tool-bar-lines . 0))
(add-to-list 'default-frame-alist '(vertical-scroll-bars . nil))
(menu-bar-mode -1)
(tool-bar-mode -1)
(scroll-bar-mode -1)

(ignore-errors (load-theme 'modus-vivendi t))

(setq inhibit-startup-screen t
      initial-scratch-message ""
      ring-bell-function 'ignore
      make-backup-files nil
      auto-save-default nil
      create-lockfiles nil
      warning-minimum-level :error
      native-comp-async-report-warnings-errors 'silent)
(when (boundp 'use-short-answers) (setq use-short-answers t))

(fido-vertical-mode 1)

;; Esc cancels prompts
(define-key minibuffer-local-map [escape] #'minibuffer-keyboard-quit)

;; =========================================================
;; 2. C++ EDITING
;; =========================================================
(setq-default indent-tabs-mode nil
              tab-width 2)
(setq c-default-style '((c++-mode . "stroustrup") (other . "gnu"))
      c-basic-offset 2)

;; =========================================================
;; 3. VIM HERE
;; =========================================================
(setq evil-want-C-u-scroll t)
(when (>= emacs-major-version 28) (setq evil-undo-system 'undo-redo))

(require 'evil)
(require 'evil-nerd-commenter)

(evil-mode 1)
(evilnc-default-hotkeys nil t)
(evil-define-key '(normal visual) 'global "gc" #'evilnc-comment-operator)

;; jk to escape. Disabled for speed: it checks every key you type.
;; Re-enable by removing the semicolons on the next 4 lines.
;; (require 'evil-escape)
;; (evil-escape-mode 1)
;; (setq-default evil-escape-key-sequence "jk")
;; (setq-default evil-escape-delay 0.2)

(define-key evil-motion-state-map "H" #'evil-first-non-blank)
(define-key evil-motion-state-map "L" #'evil-end-of-line)

;; =========================================================
;; 4. FILE MANAGER (Dired) with Vim keys
;; =========================================================
(setq dired-kill-when-opening-new-dired-buffer t)

(with-eval-after-load 'dired
  (evil-set-initial-state 'dired-mode 'normal)
  (add-hook 'dired-mode-hook #'evil-normal-state)

  ;; remove Dired's own Space and n, so Space is our leader again
  (define-key dired-mode-map (kbd "SPC") nil)
  (define-key dired-mode-map "n" nil)

  (evil-define-key 'normal dired-mode-map
    "j" #'dired-next-line
    "k" #'dired-previous-line
    "l" #'dired-find-file
    "h" #'dired-up-directory
    "-" #'dired-up-directory
    (kbd "RET") #'dired-find-file
    "n" #'my/new-file
    "+" #'dired-create-directory
    "R" #'dired-do-rename
    "C" #'dired-do-copy
    "D" #'dired-do-delete
    "m" #'dired-mark
    "u" #'dired-unmark
    "gr" #'revert-buffer
    "q" #'quit-window))

;; =========================================================
;; 5. FILE HELPERS
;; =========================================================
(defun my/file-buffer-p (b)
  "Non-nil if buffer B is a real file or a folder (not a log)."
  (or (buffer-file-name b)
      (with-current-buffer b (derived-mode-p 'dired-mode))))

(setq switch-to-prev-buffer-skip
      (lambda (_w b _bury) (not (my/file-buffer-p b))))

(defun my/switch-file ()
  "Pick among open files and folders only."
  (interactive)
  (let ((names (mapcar #'buffer-name (seq-filter #'my/file-buffer-p (buffer-list)))))
    (switch-to-buffer (completing-read "Open files: " names nil t))))

(defun my/new-file ()
  "Create a new file in the current folder. Enter uses exactly what you type."
  (interactive)
  (let* ((name (read-string (format "New file in %s: " default-directory)))
         (path (expand-file-name name default-directory)))
    (unless (string-empty-p name)
      (find-file path)
      (unless (file-exists-p path)
        (set-buffer-modified-p t)
        (save-buffer)))))

(defun my/escape-all ()
  "Cancel any prompt, close all extra panels, go back to the file."
  (interactive)
  (if (active-minibuffer-window)
      (progn (select-window (active-minibuffer-window))
             (abort-recursive-edit))
    (let ((w (seq-find (lambda (w) (my/file-buffer-p (window-buffer w)))
                       (window-list))))
      (when w (select-window w))
      (delete-other-windows)
      (evil-normal-state))))

(defun my/copy-all ()
  "Copy the whole file to the clipboard."
  (interactive)
  (kill-new (buffer-substring-no-properties (point-min) (point-max)))
  (message "Copied whole file"))

;; =========================================================
;; 6. TEMPLATES (any file in ~/.emacs.d/templates/)
;; =========================================================
(defvar my/template-dir (expand-file-name "~/.emacs.d/templates/"))
(make-directory my/template-dir t)

(defun my/insert-template ()
  "Pick a template and insert it where the cursor is. Nothing is deleted."
  (interactive)
  (let ((files (directory-files my/template-dir nil "^[^.]")))
    (if (null files)
        (message "No templates yet. Put files in %s (Space t)" my/template-dir)
      (let* ((name (completing-read "Template: " files nil t))
             (n (cadr (insert-file-contents
                       (expand-file-name name my/template-dir)))))
        (forward-char n)))))

(defun my/open-templates ()
  (interactive)
  (dired my/template-dir))

;; =========================================================
;; 7. COMPILE AND RUN
;; =========================================================
(setq compilation-always-kill t
      compilation-ask-about-save nil
      compilation-scroll-output t)

;; output panel on the right, 50% of the screen width
(add-to-list 'display-buffer-alist
             '("\\*compilation\\*"
               (display-buffer-in-direction)
               (direction . right)
               (window-width . 0.5)))

(with-eval-after-load 'compile
  (evil-define-key '(normal motion) compilation-mode-map
    (kbd "RET") #'compile-goto-error))

(defun my/exe-name ()
  (concat (file-name-sans-extension (file-name-nondirectory buffer-file-name))
          ".exe"))

(defun my/ready-p ()
  (cond ((not buffer-file-name)
         (message "Save the file first (Space s)") nil)
        ((not (derived-mode-p 'c++-mode))
         (message "Not a C++ file") nil)
        (t t)))

(defvar my/pch-dir "C:/Users/sol/Codes/pch"
  "Folder holding bits/stdc++.h and its precompiled .gch")

(defun my/compile ()
  "Save, then compile (uses precompiled stdc++.h). Stops at the first error."
  (interactive)
  (when (my/ready-p)
    (when (buffer-modified-p) (save-buffer))
    (compile (format "g++ -std=c++17 -pipe -Wall -Wextra -Wfatal-errors -I \"%s\" \"%s\" -o \"%s\""
                     my/pch-dir
                     (file-name-nondirectory buffer-file-name)
                     (my/exe-name)))))

(defun my/run-clipboard ()
  "Run the program using whatever is in the clipboard as input."
  (interactive)
  (when (my/ready-p)
    (if (not (file-exists-p (my/exe-name)))
        (message "No program yet - compile first (Space c)")
      (let* ((in (expand-file-name "cp_input.txt" temporary-file-directory))
             (text (replace-regexp-in-string
                    "\r" "" (or (ignore-errors (current-kill 0 t)) "")))
             (coding-system-for-write 'utf-8-unix))
        (with-temp-file in
          (insert text)
          (unless (string-suffix-p "\n" text) (insert "\n")))
        (compile (format "\"%s\" < \"%s\""
                         (my/exe-name) (convert-standard-filename in)))))))

(defvar my/source-window nil "The code window to return to after running.")

(defun my/back-to-code ()
  "Move the cursor back to the code window."
  (when (window-live-p my/source-window)
    (select-window my/source-window)))

(defun my/run ()
  "Run the program and type the input yourself in the right panel."
  (interactive)
  (when (my/ready-p)
    (if (not (file-exists-p (my/exe-name)))
        (message "No program yet - compile first (Space c)")
      (setq my/source-window (selected-window))
      (let* ((buf (compile (format "\"%s\"" (my/exe-name)) t))
             (win (and buf (get-buffer-window buf))))
        (when win
          (select-window win)
          (goto-char (point-max))
          (evil-insert-state))))))

(add-hook 'compilation-finish-functions
          (lambda (buf _status)
            (when (eq (window-buffer (selected-window)) buf)
              (my/back-to-code))))

(defun my/explain-exit (buf status)
  "Append a plain-English crash reason when the program crashes."
  (when (string-match "exited abnormally with code \\([0-9]+\\)" status)
    (let* ((code (string-to-number (match-string 1 status)))
           (msg (cdr (assq code
                           '((5   . "Segmentation fault (invalid memory access)")
                             (253 . "Stack overflow (infinite or too deep recursion)")
                             (148 . "Division by zero")
                             (3   . "Aborted (abort() or failed assert)")
                             (9   . "Crashed (uncaught exception / terminate)"))))))
      (when msg
        (with-current-buffer buf
          (let ((inhibit-read-only t))
            (save-excursion
              (goto-char (point-max))
              (insert (format "\n>>> %s\n" msg)))))))))
(add-hook 'compilation-finish-functions #'my/explain-exit)

;; =========================================================
;; 8. KEYS
;; =========================================================
(evil-set-leader '(normal visual motion) (kbd "SPC"))

(defun my/leader-key (key fn)
  (evil-define-key '(normal visual motion) 'global
    (kbd (concat "<leader>" key)) fn))

(my/leader-key "c" #'my/compile)
(my/leader-key "r" #'my/run-clipboard)
(my/leader-key "i" #'my/run)
(my/leader-key "q" #'my/escape-all)
(my/leader-key "n" #'my/new-file)
(my/leader-key "f" #'find-file)
(my/leader-key "b" #'my/switch-file)
(my/leader-key "l" #'next-buffer)
(my/leader-key "h" #'previous-buffer)
(my/leader-key "k" #'kill-current-buffer)
(my/leader-key "p" #'my/insert-template)
(my/leader-key "t" #'my/open-templates)
(my/leader-key "y" #'my/copy-all)
(my/leader-key "s" #'save-buffer)
(my/leader-key "e" #'dired-jump)
(my/leader-key "E" #'dired)
