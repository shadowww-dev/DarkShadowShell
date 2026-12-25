.pragma library
// the words of the login screen in the shell's languages (rice-sddm sync writes lang)
var words = {
    pl: { "Press any key to sign in": "Naciśnij dowolny klawisz, aby się zalogować", "Password": "Hasło", "That's not the password": "To nie jest hasło",
          "Caps Lock is on": "Caps Lock jest włączony", "Signing in...": "Logowanie...", "Welcome": "Witaj", "Sure?": "Na pewno?", "Esc goes back": "Esc wraca" },
    de: { "Press any key to sign in": "Drücke eine Taste zum Anmelden", "Password": "Passwort", "That's not the password": "Das ist nicht das Passwort",
          "Caps Lock is on": "Feststelltaste ist an", "Signing in...": "Anmelden...", "Welcome": "Willkommen", "Sure?": "Sicher?", "Esc goes back": "Esc: zurück" },
    es: { "Press any key to sign in": "Pulsa una tecla para entrar", "Password": "Contraseña", "That's not the password": "Esa no es la contraseña",
          "Caps Lock is on": "Bloq Mayús activado", "Signing in...": "Entrando...", "Welcome": "Bienvenido", "Sure?": "¿Seguro?", "Esc goes back": "Esc vuelve" },
    fr: { "Press any key to sign in": "Appuyez sur une touche pour vous connecter", "Password": "Mot de passe", "That's not the password": "Ce n'est pas le mot de passe",
          "Caps Lock is on": "Verr. Maj. est activé", "Signing in...": "Connexion...", "Welcome": "Bienvenue", "Sure?": "Vraiment ?", "Esc goes back": "Échap : retour" }
}
function tr(lang, t) { var l = words[lang] || words[String(lang).split(/[-_]/)[0]]; return l && l[t] ? l[t] : t }
