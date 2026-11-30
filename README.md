# SheSafe

Application Flutter + Firebase qui aide les femmes à se sentir en sécurité quand elles se déplacent en Tunisie.
Langues : français, arabe, anglais.

## Ce que fait l'application

| Écran | Fonction |
| --- | --- |
| Connexion | Inscription avec nom, téléphone, e-mail, mot de passe (Firebase Auth) |
| Carte | Position en direct (OpenStreetMap, gratuit, sans clé API) et signalements de la communauté |
| SOS | Appui long, 5 s pour annuler, puis SMS avec la position aux contacts (marche **sans internet**) + notification aux contacts qui ont SheSafe. Position mise à jour chaque minute. Appel rapide 197 / 190 |
| Trajet (Walk With Me) | Le contact suit le trajet en direct sur une page web, sans installer l'application. Mode taxi / louage avec le numéro de la voiture. « Ça va ? » à l'heure prévue, alerte si pas de réponse |
| Contacts | Jusqu'à 5 contacts de confiance |
| Faux appel | Un faux appel entrant pour quitter une situation gênante |
| Réglages | Langue, numéros d'urgence (197, 190, 198, 1899), déconnexion, suppression du compte et des données |

## Architecture (MVC)

```
lib/
  main.dart, app.dart, theme.dart
  models/        Données : TrustedContact, Trip, SafetyReport
  views/         Écrans (une classe par écran)
  controllers/   Logique : auth, contacts, SOS, trajet, signalements, langue, notifications
  services/      Accès au téléphone : GPS, SMS / appels, numéros
  l10n/          Textes FR / AR / EN
functions/       Serveur (Cloud Functions) : notification SOS, trajets en retard
hosting/         Page web de suivi du trajet (Firebase Hosting)
firestore.rules  Règles de sécurité de la base de données
```

Base de données Firestore :

| Collection | Contenu |
| --- | --- |
| `users/{uid}` | nom, téléphone, jeton de notification |
| `users/{uid}/contacts` | contacts de confiance |
| `trips` | trajets Walk With Me (statut, heure prévue, dernière position, plaque) |
| `alerts` | alertes SOS |
| `reports` | signalements anonymes (position arrondie à ~100 m, masqués après 3 abus) |

## Installation (une seule fois)

Il faut : Flutter 3.27 ou plus récent, Android Studio, Node.js 20, un compte Google, et un **vrai téléphone Android** (les SMS et appels ne marchent pas sur l'émulateur).

### 1. Créer le dossier Android

Dans un terminal, dans le dossier `shesafe` :

```bash
flutter create . --org tn.supcom --platforms android --project-name shesafe
python tool/patch_android.py
```

(Sous Windows : `py tool/patch_android.py`.) Le script ajoute les permissions (localisation, notifications), met `minSdk` à 23 et nomme l'application « SheSafe ».

### 2. Créer le projet Firebase

1. Sur [console.firebase.google.com](https://console.firebase.google.com), créez un projet `shesafe` (le plan gratuit Spark suffit pour commencer).
2. **Authentication** → Commencer → activez **E-mail/Mot de passe**.
3. **Firestore Database** → Créer une base → région `europe-west1` → mode production.
4. Ajoutez une **application Web** (icône `</>`) : pas besoin de copier la config, c'est pour la page de suivi.

### 3. Relier l'application à Firebase

```bash
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
flutterfire configure --project=VOTRE_ID_PROJET --platforms=android
```

Cela crée `lib/firebase_options.dart` et `android/app/google-services.json`.

### 4. Envoyer les règles et la page de suivi

```bash
firebase use VOTRE_ID_PROJET
firebase deploy --only firestore,hosting
```

### 5. Lancer l'application

Branchez le téléphone (mode développeur + débogage USB activés), puis :

```bash
flutter pub get
flutter run
```

### 6. (Optionnel) Le serveur : notifications et contrôle des retards

Les Cloud Functions demandent le plan **Blaze** (carte bancaire), mais restent dans le quota gratuit pour un projet comme le nôtre. Mettez une **alerte budget à 1 $** (Console Google Cloud → Facturation → Budgets).

```bash
cd functions && npm install && cd ..
firebase deploy --only functions
```

Sans cette étape, l'application marche quand même : SOS par SMS, suivi du trajet, et alerte de retard depuis le téléphone. Il manque seulement les notifications push et le contrôle des retards côté serveur (utile si le téléphone est éteint).

## Tester pour la démo

1. Créez 2 comptes sur 2 téléphones (A = Yasmine, B = sa mère). Sur A, ajoutez le numéro de B comme contact.
2. **SOS** sur A : appui long → 5 s → l'application SMS s'ouvre avec le message et le lien de la carte → Envoyer. Si les fonctions sont déployées, B reçoit aussi une notification.
3. **Trajet** sur A : choisissez B, une destination, 10 min, mode taxi avec une plaque → B reçoit un SMS avec le lien et suit A en direct.
4. Laissez passer l'heure prévue : A voit « Ça va ? ». Sans réponse 5 min : SMS de retard (et notification si les fonctions sont déployées).
5. **Carte** : ajoutez un signalement, puis signalez-le comme abus depuis 3 comptes : il disparaît.
6. **Réglages** : passez en arabe, l'écran passe de droite à gauche.

## Limites connues

- Le SMS s'ouvre prêt à envoyer : l'utilisatrice appuie sur « Envoyer ». Google Play interdit l'envoi automatique de SMS pour ce type d'application.
- Le contact n'a pas besoin de l'application : il reçoit un SMS et un lien. Il ne confirme pas encore qu'il accepte d'être contact de confiance.
- Android d'abord. iOS demanderait des réglages en plus (Apple, notifications).
- SheSafe n'appelle pas la police toute seule. En cas de danger : 197.
