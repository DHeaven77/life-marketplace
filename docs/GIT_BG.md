# Git / GitHub — предаване

Архивът съдържа `.git` с история, а отделният `life-marketplace.bundle` е преносимо копие на Git историята. Може да използвате единия метод, не и двата едновременно.

1. Инсталирайте Git от https://git-scm.com/downloads . Създайте GitHub repository с име `life-marketplace` (Private е разумен избор за задача за подбор). Не добавяйте автоматичен README, license или .gitignore, защото вече има история.
2. В PowerShell: разархивирайте ZIP и отидете в папката `life-marketplace`. Проверете:

```powershell
cd C:\Projects\life-marketplace
git status
git log --oneline
git remote -v
```

Ако сте взели само bundle, вместо това: `git clone C:\Downloads\life-marketplace.bundle life-marketplace`, след това `cd life-marketplace` и `git remote remove origin` (bundle е локалният origin).

3. Свържете вашето празно GitHub repository и качете историята:

```powershell
git remote add origin https://github.com/YOUR_USERNAME/life-marketplace.git
git branch -M main
git push -u origin main
```

При съществуващ origin: `git remote set-url origin ...`. Git Credential Manager ще ви предложи удостоверяване през браузъра. Не поставяйте токени в кода или URL. Не използвайте force push, ако има чужда история.

4. След реални тестове добавете доказателствата и резултатите в docs (без пароли/лични данни):

```powershell
git add docs/TESTING_BG.md
git commit -m "Record Qbox integration and acceptance test results"
git push
```

5. Дайте достъп на проверяващия през Settings → Collaborators на GitHub, ако repo е private. Проверете че `fxmanifest.lua`, SQL, source и `web/dist` присъстват. Посочете честно какво е проверено. Не е създадено онлайн repo от асистента; предоставен е локален Git repository.
