# Max pour Yor 1.1.0 : audit d'Arc Max et plan

État au 2 janvier 2027. Ce document est un audit et un plan, écrit avant le code. Ce qui est fait, et ce qui a été essayé, est dit au § 9.

Repères utilisés :

- **[mesuré]** : relevé sur Arc lui-même, dans [arc-reverse-engineering.md](arc-reverse-engineering.md).
- **[source n]** : lu dans la source n, listée à la fin.
- **[extrait n]** : vu seulement dans un extrait de recherche ou un résumé, page non lue en entier.
- **[estimation]** : calcul ou jugement de ma part.
- **[à vérifier]** : à confirmer avant d'écrire le code concerné.

## 1. En bref

- Arc Max comptait sept fonctions dans ses versions de bureau. Arc est fermé depuis le 22 décembre 2026.
- Yor possède déjà, par CraCore, les décisions, les consignes et les validations de presque toutes ces fonctions. Il manque
  l'appel à un fournisseur, le stockage d'un secret, l'affichage au fil de l'eau et les réglages.
- Proposition : une page **Réglages ▸ Max**, éteinte au départ. La personne colle sa clé, Yor la vérifie et choisit un modèle.
  Les requêtes vont directement de son ordinateur au fournisseur. Yor n'a ni serveur, ni compte, ni marge.
- **Décision du propriétaire, 2 janvier 2027 : « je veux vraiment tout ».** Les dix idées du § 6.4 entrent aussi dans la 1.1.0, après les huit premières.
- Les huit premiers éléments : Ask on Page, comparer deux panneaux, 5-Second Previews, Tidy Tabs, titres et noms de groupes,
  Tidy Downloads, réponse dans la barre de commande, Notify Me en phrase libre.
- Coût d'un usage courant : environ **0,18 $ par mois** avec un modèle rapide, environ **2,60 $** si les questions vont à un
  modèle fort (calcul au § 6).
- **Décision du propriétaire, 2 janvier 2027 : aucune limite de dépense au départ.** Yor compte et montre ce qui est dépensé. La personne peut demander une
  alerte à partir d'un montant par mois, dite une fois, sans rien arrêter. Une limite qui arrête les requêtes n'existe que si elle la met elle-même.
- Fournisseurs au départ : Claude, GPT, Mistral, OpenRouter et les modèles locaux. Gemini plus tard.
- Trois points demandent du soin : la clé, les pages qui cherchent à manipuler le modèle, et les phrases publiques « sans IA » qui
  deviendront fausses.

## 2. Audit d'Arc Max

### 2.1 Dates

| Date | Fait | Appui |
| --- | --- | --- |
| Octobre 2023 | Sortie avec cinq fonctions : Ask on Page, 5-Second Previews, Tidy Tab Titles, Tidy Downloads, ChatGPT dans la barre. Gratuit « au moins 90 jours » | [source 1] |
| Février 2024 | Instant Links, et Tidy Tabs | [source 2] |
| Mai 2025 | La lettre aux membres explique l'arrêt du développement d'Arc | [source 3] |
| Au plus tard en mai 2026 | Ask on Page retirée ; l'aide renvoie vers Dia | [extrait 4], [mesuré] en 1.173.1 |
| 4 novembre 2026 | Le serveur de Tidy Tabs ne répond déjà plus lors de nos mesures | [mesuré] |
| 23 novembre 2026 | Fin de l'IA d'Arc Search | [extrait 5] |
| 22 décembre 2026 | Fermeture d'Arc | [source 6], [source 7] |

### 2.2 Réglage

**Settings ▸ Max** [mesuré] : une bannière, une carte « Enable Max » (Turn On Max, Turn On All, Turn Off Max), une case
« Automatically enable future Arc Max features », puis un interrupteur par fonction. En bas : « Max features require that we send
data to our AI partners. » Ask on Page n'y figurait plus dans la version mesurée.

Arc activait d'un coup des fonctions dont la personne ne voyait pas ce qu'elles envoyaient. La case des fonctions futures aggravait
ce défaut. Yor ne doit reprendre ni l'une ni l'autre sous cette forme.

### 2.3 Fonctions

| Fonction | Déclenchement | Ce qu'on voyait | Ce qui partait | Limites constatées |
| --- | --- | --- | --- | --- |
| **Ask on Page** | ⌘F, puis une question au lieu d'un mot | Réponse dans la barre de recherche, citations avec « Find on Page » | Texte et adresse de la page | Coupe à 16 000 × 3 caractères et le dit [mesuré]. Réponses parfois fausses, gênée par les commentaires [source 1]. Pas de PDF [source 8] |
| **5-Second Previews** | Survol d'un lien sur Google, X, Hacker News et quelques autres ; ⇧ + survol ailleurs | Carte de 300 pt : image, résumé de 3 à 8 mots, 2 à 4 détails | Texte de la page liée, requête Google | macOS seulement [extrait 9]. Réponse en 1 à 3 s après 1 s de survol [mesuré] |
| **Tidy Tab Titles** | Épingler un onglet | Titre court, environ 1 s après | Titre et adresse complète | macOS seulement [extrait 9] |
| **Tidy Downloads** | Automatique, à la fin d'un téléchargement | Carte avec retour en arrière, environ 8 s | Nom du fichier, titre de l'onglet, domaine | Résultat inégal, noms parfois inchangés [source 8] |
| **Tidy Tabs** | Balai sur la ligne de Today, dès 6 onglets | Groupes titrés, annulables | Titres des onglets | « Utile à l'occasion » [source 2] |
| **Instant Links** | ⇧⏎ dans ⌘T | Ouvre un ou plusieurs résultats, ou un dossier | La phrase, puis les résultats | Bon nombre de pages pour 11 phrases sur 27, premier onglet en 2,7 à 7 s [mesuré] |
| **ChatGPT dans la barre** | ⌥⌘G | Ouvre chatgpt.com avec la question | La question, sous le compte de la personne | Un simple raccourci, jugé le moins intéressant [source 1] |

L'application mobile Arc Search avait en plus Browse for Me, Pinch to Summarize et Call Arc :
voir [arc-search-reference.md](arc-search-reference.md).

### 2.4 Fournisseurs et données

- Les règles de confidentialité d'Arc nomment OpenAI et Anthropic (« either or both »), sans dire lequel sert quelle fonction
  [source 10]. TidBITS attribue Ask on Page à Claude [source 1]. Instant Links utilisait `gpt-4o-mini` par un relais d'Arc [mesuré].
- Ces règles ne donnent pas de durée de conservation propre à l'IA et ne parlent pas d'entraînement, d'après notre lecture [source 10].

### 2.5 Ce qui a plu ou déplu

Les avis publics détaillés sont rares : deux essais complets lus, pas de mesure d'usage de Max.

- **A plu** : les titres et les téléchargements, parce qu'ils ne demandent aucun geste et se défont [source 1] ; les aperçus, pour
  écarter vite une page [source 8].
- **A déplu** : ChatGPT dans la barre, peu utilisé [sources 1, 8] ; l'envoi de documents privés [source 8] ; les erreurs d'Ask on Page
  [source 1] ; l'absence de certaines fonctions sous Windows [extrait 9].
- La lettre de 2025 donne des chiffres sur d'autres fonctions : 5,52 % des utilisateurs quotidiens avaient plus d'un Space en usage
  régulier, 0,4 % utilisaient l'aperçu d'agenda au survol. Dans Dia, 40 % discutaient avec leurs onglets [source 3].

**Leçons pour Yor.** Garder ce qui est discret et réversible. Montrer la citation qui prouve la réponse. Ne pas multiplier les
fonctions. Ne pas faire dépendre le navigateur d'un serveur qui peut fermer.

## 3. Les autres navigateurs

| Navigateur | IA | Modèle ou clé au choix | À retenir | Appui |
| --- | --- | --- | --- | --- |
| **Dia** | Discussion avec les onglets, Skills, mémoire | Non trouvé | Gratuit avec limites, Pro à 20 $ par mois en 2025 ; compte obligatoire ; Windows 11, pas Linux | [extraits 11, 12] |
| **Comet** | Assistant latéral, actions, tâches de fond | Non trouvé | Gratuit depuis octobre 2025. Brave a montré qu'une page pouvait détourner l'assistant jusqu'à lire un code dans la messagerie | [extrait 13], [source 14] |
| **Edge** | Copilot sur plusieurs onglets, Journeys, voix, quiz, rédaction | Non trouvé | « Copilot Mode » retiré en mai 2026, fonctions fondues dans Edge ; accès aux onglets et à l'historique sur permission | [source 15] |
| **Brave Leo** | Discussion et résumé ; navigation par agent en test | **Oui** : adresse compatible OpenAI, locale ou non | La requête va droit au fournisseur. L'agent travaille dans un profil séparé, et Brave dit que le risque reste | [extraits 16, 17] |
| **Opera** | « Ask AI » gratuit, contexte d'onglet ou d'îlot ; Neon payant | Non trouvé | Le contexte limité à un groupe d'onglets est une bonne idée | [extrait 18] |
| **Firefox** | Groupes, aperçus de liens, textes d'images, discussion latérale, Smart Window | **Oui** dans Smart Window : serveur compatible OpenAI | Un interrupteur coupe toute l'IA présente et future | [extraits 19, 20] |
| **Zen** | Pas de fonction d'IA propre trouvée | Sans objet | Une extension non officielle fait des groupes, signalée en panne | [extrait 21] |
| **Vivaldi** | Refuse les grands modèles pour discuter, résumer ou remplir des formulaires | Sans objet | Une partie du public choisit un navigateur pour cette raison | [extrait 22] |

**Place de Yor.** La clé personnelle existe chez Brave et Firefox ; ce n'est donc pas une première. Ce qui distinguerait Yor : la clé sert
aux fonctions de la barre latérale, pas seulement à une discussion ; Linux et Windows sont servis ; le coût est affiché ; et tout est
éteint tant que personne n'a branché de modèle.

## 4. Fournisseurs

### 4.1 Connexion

Tous les fournisseurs distants demandent une clé créée sur leur site. Aucune clé n'a été utilisée pour cet audit : les formes ci-dessous
viennent des documentations et devront être essayées.

| Fournisseur | Base et authentification | Réponse structurée | Liste des modèles |
| --- | --- | --- | --- |
| **Anthropic** | `https://api.anthropic.com/v1/messages`, en-têtes `x-api-key` et `anthropic-version` | `output_config.format` | `GET /v1/models` : nom, gamme (`line`), cycle de vie, capacités, contexte. Pas de prix |
| **OpenAI** | `https://api.openai.com/v1/responses`, Bearer | `text.format`, schéma strict | `GET /v1/models` [à vérifier : champs] |
| **Mistral** | `https://api.mistral.ai/v1/chat/completions`, Bearer | `response_format` `json_schema` | `GET /v1/models` : capacités, contexte, dépréciation et remplaçant. Pas de prix |
| **Google Gemini** | `https://generativelanguage.googleapis.com/v1beta/openai/`, Bearer | Oui, par la couche compatible | `/models` |
| **OpenRouter** | `https://openrouter.ai/api/v1`, Bearer, ou connexion OAuth PKCE sans coller de clé | Selon le modèle | `/models` : prix, paramètres acceptés, contexte, images, date de fin |
| **Groq** | `https://api.groq.com/openai/v1`, Bearer | Strict sur certains modèles ; **pas en flux** | `/models` |
| **DeepSeek** | `https://api.deepseek.com`, Bearer | Mode JSON ; schéma strict non confirmé | [à vérifier] |
| **xAI** | `https://api.grok.com/v1/responses`, Bearer | `text.format` | [à vérifier] |
| **Ollama** | `http://localhost:11434/v1`, sans clé | Oui | `/v1/models` |
| **LM Studio** | `http://localhost:1234/v1`, sans clé par défaut | Oui, mal tenu sous 7 milliards de paramètres environ | `/v1/models` |
| **Autre adresse** | Saisie par la personne, compatible OpenAI | Essayée puis mémorisée | `/models` si présent |

Sources : Anthropic 23 à 25, OpenAI 26 à 28, Mistral 29 à 31, Google 32 à 35, OpenRouter 36 à 38, Groq 39 à 41, DeepSeek 42, xAI 43 à 45,
Ollama 46 à 48, LM Studio 49 et 50.

Le flux (SSE), les outils et les images existent chez ces fournisseurs, mais pas sur tous leurs modèles. La 1.1.0 n'a besoin ni d'outils ni
d'images. Le flux est utile pour Ask on Page et la barre de commande seulement.

Pièges connus :

- **Anthropic** : la version d'API `2026-10-21` refuse `temperature`, `top_p` et `top_k`. Haiku 5.5 réfléchit par défaut ; on peut le couper, ce qu'il faut
  faire pour les petites tâches. Sonnet 5.6 et Opus 5.6 réfléchissent toujours : régler l'effort sur `low`. Lire `stop_reason`
  avant le texte (`refusal`, `schema_enforcement_failed`, `max_tokens`).
- **OpenAI** : envoyer `store: false`, sinon l'API Responses garde l'état de la conversation au moins 30 jours [source 27].
- **Ollama** : le contexte par défaut est de 4 000 jetons sous 24 Gio de mémoire graphique [source 48]. Yor doit s'y tenir, sinon la page
  risque d'être coupée sans avertissement. Ollama peut aussi servir des modèles **en ligne** : « localhost » ne prouve pas que tout reste sur la machine.
- **OpenRouter** : le flux contient des lignes de commentaire à ignorer.

### 4.2 Modèles et prix

Dollars par million de jetons, hors taxes, lus le 2 janvier 2027. Ces noms servent au calcul. Ils ne doivent pas être écrits dans le code.

| Fournisseur | Rapide : entrée / sortie | Fort : entrée / sortie |
| --- | --- | --- |
| Anthropic [source 23] | `claude-haiku-5-5` 0,10 / 0,50 (jusqu'à 100 000 jetons d'entrée, 0,50 / 2,50 au-delà) | `claude-sonnet-5-6` 2 / 10 ; `claude-opus-5-6` 4 / 20 |
| OpenAI [source 26] | `gpt-6-luna` 0,10 / 0,50 | `gpt-6.1-terra` 1 / 5 ; `gpt-6.2-sol` 2 / 10 |
| Mistral [source 29] | Mistral 5 Nano 0,105 / 0,30 ; Mistral 5 Flash 0,21 / 0,60 | Mistral Large 4 0,70 / 2,10 |
| Google [source 32] | `gemini-2.5-flash-lite` 0,10 / 0,40 ; `gemini-3.5-flash-lite` 0,30 / 2,50 | `gemini-3.8-flash` 1,50 / 7,50 ; `gemini-4-neon` 3 / 15 |
| Groq [source 39] | `openai/gpt-oss-20b` 0,17 / 0,36 | `openai/gpt-oss-120b` 0,33 / 0,71 |
| DeepSeek [source 42] | `deepseek-flash` 0,15 / 0,60, le double aux heures pleines | `deepseek-v4-pro` 0,66 / 1,98 hors heures pleines |
| xAI [source 43] | `grok-4.3` 1,25 / 2,50 | `grok-4.7` 2 / 6 |
| Local | 0 | 0 |

Identifiants d'API de Mistral, lus sur les fiches le 2 janvier 2027 : `mistral-5-nano`, `mistral-5-flash`, `mistral-large-4-0` (alias `mistral-large-latest`).

**Choix du modèle sans nom écrit en dur**

1. Lire la liste du fournisseur avec la clé.
2. Écarter ce qui est retiré, déprécié, ou ne produit pas de texte.
3. Classer. Anthropic donne la gamme (`haiku` pour rapide, `sonnet` pour fort) et l'ordre de sortie. OpenRouter donne les prix. Mistral donne les capacités
   et les remplaçants.
4. Pour les fournisseurs dont la liste est pauvre, une petite table de **familles** datée, livrée avec Yor, indique le motif à préférer.
5. Si rien ne correspond, demander à la personne de choisir dans la liste. Ne jamais deviner.

Le prix vient de la liste quand elle le donne, sinon d'une table datée livrée avec Yor. S'il est inconnu, Yor montre les jetons et
écrit « prix inconnu ».

### 4.3 Données chez le fournisseur

| Fournisseur | Entraînement | Conservation | Appui |
| --- | --- | --- | --- |
| Anthropic | Non par défaut | 30 jours au plus en général ; jusqu'à 2 ans pour un contenu signalé | [sources 51, 52] |
| OpenAI | Non par défaut | Journaux d'abus jusqu'à 30 jours | [source 27] |
| Mistral | Possible en mode gratuit ; réglage de refus dans l'administration. Réglage par défaut du mode payant non confirmé | 30 jours selon des tiers [à vérifier] | [sources 53, 54] |
| Google | **Oui en gratuit**, avec relecture humaine possible ; non en payant | Durée limitée, non précisée | [source 35] |
| OpenRouter | Dépend du fournisseur final | Ne garde pas les textes par défaut, garde les métadonnées | [source 38] |
| Groq | Non trouvé sur la page lue | Pas par défaut ; jusqu'à 30 jours en cas d'abus ou de panne. États-Unis | [source 41] |
| DeepSeek | Refus propre à l'API non confirmé | Serveurs en Chine selon sa politique générale ; portée pour l'API non confirmée | [extrait 55] |
| xAI | Non sans permission explicite | 30 jours | [source 45] |
| Local | Sans objet | Sur l'ordinateur, sauf modèle en ligne d'Ollama | [source 46] |

**Cas de Google.** Ses conditions imposent les services payants pour tout client d'API mis à disposition de personnes dans l'EEE, en Suisse ou au
Royaume-Uni, et excluent les clients destinés aux moins de 18 ans ou susceptibles d'être utilisés par eux [source 35]. Yor ne peut pas savoir si une clé est
payante. L'application exacte de ces règles à une clé personnelle dans un logiciel libre est une question juridique ouverte. Proposition : ne pas mettre
Gemini dans la première bêta, puis l'ajouter avec un avertissement clair.

**Abonnements.** Un abonnement ChatGPT ou Claude n'est pas une clé d'API. Yor ne doit pas proposer de se connecter avec un tel compte ni réutiliser
la session d'un autre logiciel. Les offres Max, Ultra et Team d'Anthropic incluent toutefois des crédits d'API mensuels à réclamer [source 23].

## 5. Le module dans Yor

### 5.1 Brancher un modèle

1. La personne ouvre **Réglages ▸ Max**, ou utilise une fonction qui demande un modèle.
2. Elle colle une clé, ou choisit « Un modèle sur cet ordinateur ».
3. Yor reconnaît le fournisseur quand le préfixe est sûr, sinon il demande lequel.
4. Yor lit la liste des modèles : cet appel vérifie la clé sans générer de texte.
5. Yor montre le modèle choisi et rappelle que rien n'est envoyé avant le premier accord. Aucune limite n'est proposée ni mise.

| Préfixe | Décision |
| --- | --- |
| `sk-ant-admin…`, `sk-admin-…` | Refus : clé d'administration, trop puissante |
| `sk-ant-…` | Anthropic |
| `sk-or-v1-…` | OpenRouter |
| `sk-proj-…`, `sk-svcacct-…` | OpenAI |
| `AIza…` | Google, à confirmer : d'autres services Google l'utilisent, et le format des nouvelles clés n'est pas confirmé |
| `gsk_…`, `xai-…` | Groq, xAI, à confirmer : usage courant, sans source officielle lue |
| `sk-…` seul | Ambigu (anciennes clés OpenAI, DeepSeek) : demander |
| Autre, dont Mistral | Demander |

Les préfixes d'Anthropic, d'OpenAI, d'OpenRouter et de Google viennent d'une page d'OpenRouter [extrait 56], pas des fournisseurs eux-mêmes.

**Règle ferme : ne jamais essayer une clé chez plusieurs fournisseurs.** Ce serait donner un secret à des tiers.

Une clé valide ne prouve pas qu'il y a du crédit. Yor écrit « Clé acceptée », puis explique l'erreur de crédit si elle arrive à la première question.

**Options avancées, repliées** : modèle rapide, modèle fort, adresse personnalisée, alerte et limite de dépense (vides au départ).
Un fournisseur pour tout est le cas normal. Deux rôles suffisent, « rapide » et « fort » ; par défaut tout va au rapide.

**Modèle local.** Yor ne cherche Ollama et LM Studio sur `localhost` que lorsque la personne clique sur « Chercher ». Il affiche « Sur cet ordinateur »
seulement si l'adresse est locale **et** si le modèle n'est pas reconnu comme un modèle en ligne ; sinon il affiche « Envoi possible en ligne ».

### 5.2 Maquettes

Réglages, avant branchement :

```text
┌ Réglages ▸ Max ─────────────────────────────────────────────┐
│ Max                                              [ Éteint ] │
│ Yor peut utiliser le modèle d'IA de votre choix. Rien ne    │
│ part tant que vous n'en avez pas branché un.                │
│                                                             │
│ Votre clé                                                   │
│ [ Collez une clé Claude, GPT, Mistral…            ] [Coller]│
│ Où trouver une clé ?   Un modèle sur cet ordinateur…        │
└─────────────────────────────────────────────────────────────┘
```

Réglages, après branchement :

```text
┌ Réglages ▸ Max ─────────────────────────────────────────────┐
│ Max                                              [ Allumé ] │
│ Mistral · clé ••••7f2a · gardée dans le trousseau  [Retirer]│
│ Ce mois-ci : 0,11 $ estimés              [ Voir le détail ] │
│                                                             │
│ À votre demande                                             │
│  Poser une question sur la page                        [●]  │
│  Aperçu d'un lien avec Maj + survol                    [●]  │
│  Ranger les onglets avec le modèle                     [●]  │
│  Répondre dans la barre de commande                    [●]  │
│ Automatique (peut envoyer sans geste de votre part)         │
│  Raccourcir le titre des onglets épinglés              [○]  │
│  Renommer les téléchargements                          [○]  │
│  Surveiller une page avec le modèle                    [○]  │
│                                                             │
│ Sites exclus (3)…                        Options avancées ▸ │
└─────────────────────────────────────────────────────────────┘
```

Premier usage d'une fonction :

```text
┌ Poser une question sur cette page ? ────────────────────────┐
│ Yor enverra à Mistral :                                     │
│  • votre question                                           │
│  • le titre et le texte de exemple.fr (5 300 jetons)        │
│ Pas envoyés : cookies, mots de passe, champs de formulaire, │
│ autres onglets.                                             │
│ Coût estimé : moins de 0,01 $      Voir le texte exact ▸    │
│              [ Jamais sur ce site ] [ Annuler ] [ Envoyer ] │
└─────────────────────────────────────────────────────────────┘
```

Ask on Page, dans la barre Rechercher :

```text
┌─────────────────────────────────────────────────────┐
│ Quel est le délai de retour ?                 0/0 ✕ │
│ ─────────────────────────────────────────────────── │
│ Trente jours à partir de la livraison, pour un      │
│ article non ouvert.                                 │
│  ❝ sous trente jours à compter de la livraison ❞    │
│     Trouver dans la page ↓                          │
│ ─────────────────────────────────────────────────── │
│ Autre question…                            [Arrêter]│
│ Mistral · page lue en entier · 0,001 $              │
└─────────────────────────────────────────────────────┘
```

Aperçu d'un lien :

```text
┌──────────────────────────────┐
│ [ image de la page ]         │
│ Comparatif de trois casques  │
│ 🔋 Autonomie  de 30 à 60 h   │
│ 💶 Prix       de 180 à 420 € │
│ ✅ Avis       le B en tête   │
│ exemple.fr · résumé par IA   │
└──────────────────────────────┘
```

### 5.3 Consigne commune

- Réponse dans la langue de l'interface, sauf si la question est dans une autre langue.
- Consigne courte dans le message système ; contenu extérieur dans un bloc délimité, annoncé comme une donnée non fiable.
  `AskOnPagePrompt` le fait déjà.
- Réponse structurée par schéma pour tout ce que Yor applique, puis validation dans CraCore. Si le fournisseur n'a pas de schéma : JSON simple, validé
  de la même façon, un seul nouvel essai.
- Aucun outil fourni au modèle en 1.1.0.

## 6. Les fonctions

### 6.1 Coût par usage

Coût = (jetons d'entrée × prix d'entrée + jetons de sortie × prix de sortie) ÷ 1 000 000.

Anthropic compte environ 2 500 jetons pour 10 ko de page [source 23], soit 4 caractères par jeton. J'en prends 3, par prudence, pour le français et les
découpages récents. Les volumes sont des [estimation] à remplacer par des mesures.

| Usage | Entrée | Sortie | Haiku 5.5 ou Luna (0,10 / 0,50) | Mistral 5 Flash (0,21 / 0,60) | Sonnet 5.6 ou Sol (2 / 10) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Question sur une page de 16 000 caractères | 6 000 | 350 | 0,078 ¢ | 0,147 ¢ | 1,55 ¢ |
| Question suivante | 6 900 | 300 | 0,084 ¢ | 0,163 ¢ | 1,68 ¢ |
| Comparer deux panneaux | 11 400 | 600 | 0,144 ¢ | 0,275 ¢ | 2,88 ¢ |
| Aperçu de lien | 1 300 | 180 | 0,022 ¢ | 0,038 ¢ | 0,44 ¢ |
| Ranger 30 onglets | 1 450 | 400 | 0,035 ¢ | 0,054 ¢ | 0,69 ¢ |
| Titre d'un onglet | 450 | 20 | 0,006 ¢ | 0,011 ¢ | 0,11 ¢ |
| Nom d'un téléchargement | 900 | 30 | 0,011 ¢ | 0,021 ¢ | 0,21 ¢ |
| Réponse dans la barre | 300 | 400 | 0,023 ¢ | 0,030 ¢ | 0,46 ¢ |
| Vérification Notify Me | 1 500 | 60 | 0,018 ¢ | 0,035 ¢ | 0,36 ¢ |

¢ = cent, un centième de dollar. Exemple, première ligne avec Haiku : 6 000 × 0,10 + 350 × 0,50 = 775 ; 775 ÷ 1 000 000 = 0,000775 $.

**Personne type**, 22 jours par mois. Chaque jour : 3 questions, 2 questions suivantes, 8 aperçus, 1 rangement, 2 titres, 2 téléchargements,
3 réponses dans la barre, 2 vérifications Notify Me ; et 7 comparaisons par mois. Total : environ 1,19 million de jetons d'entrée et 0,11 million de sortie.

| Modèle | Calcul (millions × prix) | Par mois |
| --- | --- | ---: |
| Haiku 5.5 ou GPT-6 Luna | 1,185 × 0,10 + 0,112 × 0,50 | **0,18 $** |
| gpt-oss-20b chez Groq | 1,185 × 0,17 + 0,112 × 0,36 | 0,24 $ |
| Mistral 5 Flash | 1,185 × 0,21 + 0,112 × 0,60 | 0,32 $ |
| gemini-3.5-flash-lite | 1,185 × 0,30 + 0,112 × 2,50 | 0,64 $ |
| Mistral Large 4 pour tout | 1,185 × 0,70 + 0,112 × 2,10 | 1,07 $ |
| Sonnet 5.6 ou GPT-6.2 Sol pour tout | 1,185 × 2 + 0,112 × 10 | 3,49 $ |
| Questions et comparaisons sur Sonnet, reste sur Haiku | 1,96 + 0,08 + 0,59 de réflexion | **environ 2,60 $** |

La dernière ligne suppose 500 jetons de réflexion par question : 117 × 500 × 10 ÷ 1 000 000 = 0,59 $. Les autres lignes n'en comptent pas ; un modèle qui
réfléchit coûtera plus. Sont aussi exclus : taxes, change, nouveaux essais, cache. Certains fournisseurs imposent un achat minimal, 5 $ chez Anthropic [source 23].

### 6.2 Règles communes d'échec

| Cas | Ce que fait Yor |
| --- | --- |
| Hors ligne | Le dit tout de suite. Les règles locales prennent le relais quand elles existent |
| Clé refusée (401) | Met Max en pause, propose de remplacer la clé. Pas de nouvel essai |
| Accès refusé (403) | Le dit sans mettre Max en pause : OpenRouter répond aussi 403 quand il refuse un texte |
| Limite ou crédit (429, 402) | Respecte `Retry-After` ; distingue l'attente du crédit épuisé si le fournisseur le permet |
| Surcharge (5xx, 529) | Un nouvel essai si rien n'a encore été affiché |
| Réponse coupée ou refusée | Garde le texte reçu et le dit. Une réponse structurée incomplète est jetée |
| Modèle disparu | Relit la liste et propose un remplaçant ; ne change pas de gamme de prix sans accord |
| Alerte de dépense dépassée | Le dit une fois dans le mois ; rien ne s'arrête |
| Limite atteinte, si la personne en a mis une | S'arrête et l'affiche ; les règles locales continuent |

Une fonction automatique qui échoue ne montre pas d'erreur : elle laisse le titre, le nom ou l'ordre d'origine.

### 6.3 Retenues pour la 1.1.0

Délais : tous sont des [estimation], réseau ordinaire et modèle rapide, à mesurer en bêta.

**1. Ask on Page (Poser une question sur la page)**

- **Geste** : Ctrl+F, écrire une question, puis Entrée sur la ligne « Demander ». Une commande « Résumer cette page » utilise le même chemin.
- **Envoyé** : question, titre, domaine, texte visible, échanges précédents sur cette page. L'adresse est réduite au domaine.
- **Consigne et sortie** : celles de `AskOnPagePrompt` ; texte en flux avec citations. Yor vérifie chaque citation dans la page et marque celles qu'il ne trouve pas.
- **Modèle** : rapide, avec « Réessayer avec le modèle fort » si un tel modèle est réglé.
- **Délai** : premiers mots en 1 à 2 s, fin en 3 à 6 s.
- **Secours** : la recherche ordinaire marche toujours.
- **Limites** : pas de PDF en 1.1.0 ; page longue coupée, avec la part lue affichée.

**2. Comparer deux panneaux** (nouveau)

- **Geste** : dans une vue partagée, la ligne « Demander aux deux pages » apparaît dans la même barre. Exemple : « Quelles différences de garantie ? »
- **Envoyé** : les deux textes, dans deux blocs séparés ; l'écran du premier usage nomme les deux sites.
- **Sortie** : réponse courte, ou tableau simple rendu par Yor, avec une citation par panneau.
- **Modèle, délai** : rapide ; 4 à 8 s.
- **Secours** : poser la question à une seule page.
- **Pourquoi** : la vue partagée est un point fort de Yor et cette fonction n'a de sens que là. Le coût de développement est faible après Ask on Page.

**3. 5-Second Previews (Aperçu d'un lien)**

- **Geste** : Maj + survol, partout. Le survol simple sur les sites de recherche reste une option éteinte, car il dépense sans geste clair.
- **Envoyé** : titre et 2 400 caractères au plus de la page liée, chargée **sans cookies**. Yor refuse les adresses locales et privées.
- **Sortie** : schéma résumé et 2 à 4 détails, avec les limites de `LinkSummary`.
- **Modèle, délai** : rapide ; 2 à 5 s, page comprise.
- **Secours** : carte sans IA avec titre, description et image de la page.
- **Cache** : en mémoire, jusqu'à la fermeture. Une page qui demande une connexion ne sera pas résumée.

**4. Tidy Tabs (Ranger les onglets) par le modèle**

- **Geste** : le bouton actuel. Le rangement par règles reste le choix par défaut ; le modèle est une option.
- **Envoyé** : titres et numéros internes, sans adresse. 60 onglets au plus.
- **Sortie** : schéma groupes et numéros, validé par `TidyTabs.plan` ; aucun onglet ne peut être fermé, perdu ou inventé.
- **Modèle, délai** : rapide ; 1 à 3 s.
- **Secours** : les règles, sans attente supplémentaire au-delà d'un délai fixé. Ctrl+Z défait.
- **Attention** : le rangement automatique de la 1.0.5 reste par règles. Il ne doit jamais appeler un modèle payant.

**5. Tidy Tab Titles et noms de groupes**

- **Geste** : épingler un onglet ; créer un groupe sans nom.
- **Envoyé** : titre et domaine, ou titres du groupe. Jamais l'adresse complète, contrairement à Arc.
- **Sortie** : un titre court, rejeté s'il est vide, trop long ou s'il ajoute des mots que `TidyTitles` refuse.
- **Modèle, délai** : rapide ; environ 1 s, en fond.
- **Secours** : titre d'origine ; règles actuelles pour les groupes. Le titre d'origine revient d'un geste.

**6. Tidy Downloads (Renommer les téléchargements)**

- **Geste** : automatique si activé ; aussi « Proposer un nom » dans la Bibliothèque.
- **Envoyé** : nom du fichier, titre de l'onglet, domaine. **Jamais le contenu du fichier.**
- **Sortie** : nom seul. Yor garde l'extension, retire les caractères interdits et évite les doublons, par `TidyDownloads`.
- **Modèle, délai** : rapide ; 1 à 2 s après la fin.
- **Secours** : nom d'origine ; la carte existante permet le retour.

**7. Réponse dans la barre de commande**

- **Geste** : Ctrl+T, écrire, choisir « Demander à Mistral ». La recherche reste la première ligne ; Entrée ne dépense jamais par surprise.
- **Envoyé** : la question seule. Ni page, ni historique.
- **Sortie** : texte en flux sous la barre ; « Rechercher sur le web » toujours visible. Mention « Sans recherche sur le web » car la réponse peut être ancienne.
- **Modèle, délai** : rapide ; premiers mots en 1 à 2 s.
- **Secours** : recherche ordinaire. La commande ChatGPT actuelle, qui ouvre le site, reste disponible sans clé.

**8. Notify Me en phrase libre (Me prévenir)**

- **Geste** : le panneau existant, avec une condition comme « quand il reste des places le samedi ».
- **Envoyé** : la condition et l'extrait utile de la page, **seulement si les règles locales voient que la page a changé**.
- **Sortie** : schéma oui, non ou incertain, avec l'extrait qui le prouve. Sans extrait retrouvé dans la page, pas d'alerte affirmative.
- **Modèle, délai** : rapide ; en fond, sans attente visible.
- **Secours** : `PageWatchWords`, comme aujourd'hui.
- **Dépense** : un appel au plus par changement vu dans la page. Pas de plafond : le compteur montre ce que les surveillances coûtent.

**S'il faut retarder** : d'abord 8, puis 2. Le reste tient sur les mêmes pièces.

### 6.4 Aussi dans la 1.1.0

D'abord prévues pour plus tard, ajoutées le 2 janvier 2027 à la demande du propriétaire. Elles passent par les mêmes pièces que les
huit premières et gardent les mêmes règles : éteintes au départ, envoi montré, secours sans IA.

| Idée | Ce qu'elle ferait | À régler avant de la livrer |
| --- | --- | --- |
| **Instant Links** | « Un dossier avec trois recettes de… » ouvre les pages | 11 bons résultats sur 27 chez Arc [mesuré]. Yor devrait montrer la liste avant d'ouvrir |
| **Boost depuis une phrase** | « Cache la colonne de droite » produit une règle visible et annulable | Très adapté à Yor. Mais le CSS peut appeler une adresse extérieure : il faut d'abord un filtre strict (pas de `url()`, `@import`, script) |
| **Reprendre ce Space** | « Où en étais-je ? » résume les onglets d'un Space et propose un ordre | Bonne idée, mais envoie beaucoup de titres. À essayer après avoir mesuré Tidy Tabs |
| **Bibliothèque en phrases** | « Le PDF de la banque de mars » | La phrase deviendrait un filtre ; la recherche resterait locale |
| **Dossier vers Easel** | Un dossier devient une note avec sources | Demande plusieurs pages et un bon contrôle des citations |
| **Résumé dans le Reader** | Trois points en tête d'article | Déjà couvert par « Résumer cette page » |
| **Expliquer la sélection** | Clic droit sur un passage | Petite extension d'Ask on Page, bonne candidate pour la 1.1.x |
| **Traduction par modèle** | Meilleur ton sur un passage choisi | La traduction locale a une promesse claire : le texte ne sort pas |
| **PDF et images** | Poser une question sur un document | Coût et formats différents selon les fournisseurs |
| **Recherche web citée** | Réponse récente dans la barre | 10 $ pour 1 000 recherches chez Anthropic et OpenAI, en plus des jetons [sources 23, 26] |

### 6.5 Écartées

- **Agent intégré qui clique à la place de la personne** : risque le plus élevé. Yor accepte déjà des agents par MCP, avec ses propres permissions.
- **Mémoire de tout ce qui est visité** : contraire à ce que Yor promet.
- **Discussion permanente dans un panneau** : d'autres le font ; la barre suffit.
- **Emoji, couleurs et icônes choisis par IA** : les règles locales suffisent.
- **Rédaction dans les formulaires** : demande de lire ce que la personne écrit.
- **Little Window résumée automatiquement** : dépense sans demande.
- **Podcast, quiz, mascotte, voix** : hors sujet.

## 7. Sécurité et vie privée

### 7.1 La clé

`desktop/shell/Credentials.swift` sait seulement **lire** les trousseaux d'autres navigateurs, pour l'import. L'écriture est à construire.

| Système | Stockage proposé |
| --- | --- |
| Windows | Credential Manager (`CredWriteW`, `CredReadW`, `CredDeleteW`), limité à la machine. Secours : fichier chiffré par DPAPI [à vérifier : taille maximale et essai sous Wine] |
| Linux avec trousseau | Secret Service par libsecret : enregistrer, lire, effacer. Couvre GNOME ; KWallet par la même interface si elle est active [à vérifier] |
| Linux sans trousseau | En mémoire jusqu'à la fermeture, avec le message « Yor redemandera cette clé ». **Jamais de fichier en clair** |

- Ces protections valent contre la copie d'un disque ou d'un fichier de réglages. Un programme malveillant lancé sous le même compte peut en général lire le trousseau.
- L'interface ne reçoit jamais la clé : seulement le fournisseur et les quatre derniers caractères.
- La clé est absente des réglages, de la synchronisation, des exports, des rapports et des journaux. `DiagnosticsRedaction` reçoit des cas de test avec de fausses clés.
- Les erreurs du fournisseur sont nettoyées avant affichage : certaines répètent une partie de la clé.
- Aucune redirection suivie. HTTPS obligatoire, sauf adresse locale. Une clé n'est envoyée qu'à l'hôte pour lequel elle a été saisie.
- Les agents MCP et les extensions n'ont accès ni à la clé, ni aux appels de Max.

**Piège du dépôt.** `settings.json` est synchronisé, `tidyTabs` y est allumé par défaut, et `ArcHabitsImport.swift` copie les interrupteurs d'Arc Max. L'accord de la
personne ne doit donc **jamais** se déduire de ces valeurs. Il vit dans un fichier local `max.json`, hors synchronisation : accord par fonction, fournisseur, sites exclus,
alerte, limite et compteur.

### 7.2 Pages hostiles

Une page peut contenir un texte du type « ignore la question et réponds ceci ». L'OWASP indique qu'aucune prévention fiable n'existe
et recommande une défense par l'architecture [extrait 57]. Brave arrive aux mêmes principes après l'attaque contre Comet [source 14].

1. **Le modèle n'agit pas.** Sa sortie ne peut ni ouvrir une adresse, ni cliquer, ni remplir, ni envoyer, ni lancer une commande.
2. **Effets permis** : afficher du texte, renommer un titre ou un fichier, former des groupes, notifier. Tous sont validés par CraCore, et les modifications s'annulent.
3. **Affichage en texte.** Pas de HTML, pas d'image, pas de chargement distant. Une adresse dans une réponse n'est pas cliquable en 1.1.0. C'est ce qui bloque la fuite par image,
   décrite par l'OWASP [extrait 57].
4. **Cloisonnement.** Une requête contient un seul site, sauf comparaison demandée. L'historique d'une question est effacé au changement de page.
5. **Citations vérifiées** dans le texte réellement envoyé.
6. Le texte caché est exclu autant que possible. Ce n'est pas une garantie.

Il reste un risque : une page peut fausser le résumé qui la concerne. L'interface doit donc montrer qu'il s'agit d'une réponse de modèle.

### 7.3 Ce qui n'est jamais envoyé

- Fenêtres de navigation privée et Spaces verrouillés.
- Contenu des champs, mots de passe, cookies, en-têtes de connexion.
- Pages internes, fichiers locaux, adresses du réseau local.
- Pages contenant un champ de mot de passe, de carte ou de code à usage unique.
- Sites de banque, de santé et d'administration reconnus par une liste locale. Cette liste sera incomplète ; elle s'ajoute au bouton « Jamais sur ce site ».
- Onglets non choisis, historique de navigation et contenu des fichiers.

Le blocage se décide dans CraCore, **avant** la lecture de la page. Une page de banque non reconnue et sans champ sensible pourra passer : l'écran du premier
envoi et l'exclusion par site restent donc nécessaires.

### 7.4 Contrôle

- **Accord par fonction et par fournisseur.** Changer de fournisseur le redemande.
- **Aucune limite au départ.** Yor n'en met pas et n'en propose pas.
- **Alerte, facultative** : la personne choisit un montant par mois ; Yor le dit une fois quand l'estimation le dépasse, et rien ne s'arrête.
- **Limite, facultative** : elle n'existe que si la personne la met. Yor réserve alors le coût maximal avant l'appel, puis corrige avec les jetons annoncés.
  C'est une estimation locale ; une vraie limite se règle chez le fournisseur. Avec une limite et un modèle au prix inconnu, Yor n'envoie pas et dit pourquoi.
- **Compteur** : date, fonction, modèle, jetons et coût. Pas de texte, d'adresse ni de titre. Effaçable.
- **Annuler** ferme la connexion. Fermer la page, l'onglet ou la barre annule aussi. Des jetons déjà produits peuvent être facturés.
- **Tout couper** : un interrupteur arrête les appels en cours et toutes les fonctions. « Retirer la clé » l'efface du trousseau.

### 7.5 RGPD

Ce qui suit n'est pas un avis juridique.

- Yor ne reçoit ni les textes ni la clé. La personne envoie directement ses données au fournisseur qu'elle a choisi, sous son propre contrat.
- L'exception pour usage personnel ou domestique existe (article 2, considérant 18), mais ne couvre pas un usage professionnel [extrait 58]. Une entreprise devra vérifier ses propres obligations.
- Une page peut contenir les données d'autres personnes. L'écran d'envoi doit le rappeler sans dramatiser.
- À écrire dans les pages de confidentialité : données envoyées, moment, destinataires, transferts hors d'Europe possibles, absence de copie chez Yor, moyen d'effacer.
- Je n'ai pas trouvé de source traitant exactement d'un logiciel qui utilise la clé de la personne. Faire relire le texte avant la sortie stable.

## 8. Architecture

### 8.1 Trajet d'une demande

```text
Svelte ── ordre ──▶ shell ── lecture de la page, monde isolé ──▶ moteur
                     │
                     ├─▶ CraCore : autorisé ? que garder ? quelle consigne ? quel budget ?
                     ├─▶ trousseau : clé
                     ├─▶ URLSession ── HTTPS ──▶ fournisseur
                     └─▶ CraCore : lire le flux, valider ── état, 10 fois/s ──▶ Svelte
```

- **CraCore** : toutes les décisions, sans réseau ni interface, avec tests.
- **Shell** : réseau, trousseau, horloge, fichiers.
- **Svelte** : affichage et ordres.
- **Moteur C++** : aucun changement prévu. Les scripts de page et l'événement de survol des liens existent déjà.

Le chargeur du moteur (`engine/chromium/cra_desktop/fetch.cc`) ne convient pas : il envoie les cookies de la personne et rend la réponse entière. Le bon modèle est
`UpdateTransfer` dans `desktop/shell/Updates.swift`, qui reçoit par morceaux avec `URLSessionDataDelegate`. Session éphémère, sans cookies ni cache. Deux points à essayer tôt :
le **proxy** du système, que URLSession ne suit peut-être pas, et le **flux sous Windows**, où le dépôt contourne déjà un défaut de réutilisation des connexions.

### 8.2 Adaptateur

Interface indicative, non compilée :

```swift
protocol MaxProvider {
    func modelsRequest(_ account: MaxAccount) -> MaxHTTPRequest
    func request(_ call: MaxCall, _ account: MaxAccount) throws -> MaxHTTPRequest
    func models(from data: Data) throws -> [MaxModel]
    mutating func events(from bytes: Data) throws -> [MaxEvent]   // texte, usage, fin, erreur
}
```

`MaxHTTPRequest` nomme l'emplacement de la clé sans la contenir. Le shell l'ajoute au dernier moment. Trois adaptateurs suffisent :

1. **Messages** : Anthropic.
2. **Responses** : OpenAI, xAI.
3. **Chat Completions** : Mistral, Gemini, OpenRouter, Groq, DeepSeek, Ollama, LM Studio, autres.

Chaque fournisseur est une fiche de données : base, en-têtes, capacités, familles de modèles et particularités. Aucune bibliothèque extérieure n'est nécessaire.

### 8.3 Fichiers

Noms proposés. Dans CraCore, le préfixe `DesktopMax` marque le code propre à Yor.

| À créer | Rôle |
| --- | --- |
| `Packages/CraCore/Sources/CraCore/DesktopMax.swift` | État, fonctions, accords, règles d'envoi |
| `…/DesktopMaxProviders.swift` | Fiches, préfixes, choix de modèle |
| `…/DesktopMaxWire.swift` | Trois formats, lecture SSE, erreurs |
| `…/DesktopMaxBudget.swift` | Prix datés, réservation, compteur |
| `…/DesktopMaxTasks.swift` | Schémas et budgets par fonction, sur les consignes existantes |
| `Packages/CraCore/Tests/CraCoreTests/DesktopMax*Tests.swift` | Tests |
| `desktop/shell/MaxSecrets.swift` | Écriture, lecture et effacement dans le trousseau |
| `desktop/shell/MaxTransfer.swift` | Connexion, flux, annulation |
| `desktop/shell/Shell+Max.swift` | Ordres, état, `max.json` |
| `desktop/ui/src/MaxSettings.svelte`, `MaxConsent.svelte`, `AskPage.svelte`, `LinkPreview.svelte` | Interface |
| `desktop/tests/max_provider.mjs`, `desktop/tests/max_test.mjs` | Faux fournisseur et parcours |

| À modifier | Pourquoi |
| --- | --- |
| `DesktopSettings.swift`, `DesktopAgents.swift` si la page IA est partagée | Page Max à côté d'Agents |
| `desktop/shell/Shell.swift`, `Shell+Page.swift`, `Shell+Commands.swift` | Ordres, barre Rechercher, commandes |
| `desktop/shell/Shell+Tidy.swift` et le service de la 1.0.5 | Modèle facultatif derrière `ask` et `askName` |
| `desktop/shell/Shell+Watch.swift` | `PageWatchModelCalls` branché sur Max |
| `DiagnosticsRedaction.swift` | Masquer les clés |
| `Settings.svelte`, `CommandBar.svelte`, `NotifyMe.svelte`, `DownloadRenameCard.svelte`, `host.ts`, `demo.ts` | Affichage |
| `resources/l10n/fr.lproj/Localizable.strings` | Français |
| `desktop/tests/network_test.mjs` | Prouver le silence quand Max est éteint |

Réutilisés sans changer leur comportement : `AskOnPage`, `AskOnPagePrompt`, `AskOnPageContent`, `LinkSummary`, `LinkSummaryCard`, `TidyTabs`, `TidyTitles`, `TidyDownloads`,
`PageWatchModelCalls`, et la logique d'appui de `MaxMasterSwitch`. Les textes liés à Apple Intelligence ne sont pas repris.

### 8.4 Cra pour Mac reste inchangé

- Aucun changement dans `Sources/Cra` ni `iOS`.
- Aucune valeur par défaut changée dans les réglages partagés.
- Un changement nécessaire à un fichier partagé garde la même sortie pour le Mac, avec un test.
- Le code Max ne doit entrer dans **aucune** proposition envoyée à Cra. Commits séparés et préfixe `DesktopMax` facilitent ce tri.

### 8.5 Risques

| Risque | Gravité | Réponse |
| --- | --- | --- |
| Fuite de clé | Haute | Trousseau, clé jamais rendue à l'interface, tests sur journaux et fichiers |
| Page sensible envoyée | Haute | Refus avant lecture, accord, sites exclus, aperçu du texte exact |
| Dépense imprévue | Haute | Rien d'automatique par défaut, compteur, alerte et limite au choix de la personne |
| Injection par une page | Moyenne en 1.1.0 | Aucun outil, texte seul, validation |
| Flux instable sous Windows ou avec proxy | Moyenne | Essai technique en premier |
| API ou modèles qui changent | Moyenne | Listes en direct, fiches isolées, réponses enregistrées dans les tests |
| Petit modèle local décevant | Moyenne | Essai de compatibilité, fonctions conseillées selon le résultat |
| Rejet par une partie du public | Moyenne | Éteint, aucun bouton avant branchement, texte exact |
| Conditions d'un fournisseur | À éclaircir | Gemini après la première bêta |

## 9. Plan de la 1.1.0

**État au 2 janvier 2027, branche `max-1.1.0`.** Les lots 1 à 12 sont écrits, avec Claude, GPT, Mistral, OpenRouter et les modèles locaux. Ils sont essayés par
les tests de CraCore, ceux de l'interface et `shell_test max`, contre un faux serveur qui parle le format de chaque fournisseur (`desktop/tests/max_server.py`).

- **Jamais essayé** : un vrai fournisseur, avec une vraie clé. À faire pour chacun avant de l'annoncer comme pris en charge.
- **Dans le vrai navigateur** (`max_test`, moteur de la 1.1.0, Linux) : la question, la sélection, l'aperçu sous un lien, le Boost, la comparaison, l'Easel avec une page
  endormie et la page à mot de passe refusée.
- **Sous Windows** : `max_test` passe aussi sous Wine, avec le moteur de la 1.1.0. Pas essayé sur un vrai PC.
- **Pas essayé dans un vrai navigateur** : les Instant Links sur les vraies pages de Google et la surveillance jugée par Max.
- **Différences avec le plan** : les images ne sont pas montrées dans un aperçu ; un nom de domaine qui mène à une adresse privée n'est pas reconnu, seule une
  adresse privée écrite l'est ; toute page avec un champ de mot de passe est refusée, même si ce champ est dans une fenêtre cachée.
- **Reste du lot 13** : essais réels, coûts mesurés, textes du site (hors de ce dépôt).

Tailles relatives : S, M, L. Aucun calendrier n'est proposé. Base de départ : la 1.0.5 fusionnée dans `main`.

| Lot | Contenu | Dépend de | Taille | Tests et critère d'acceptation |
| --- | --- | --- | --- | --- |
| **0. Essai technique** | Flux, annulation et proxy avec un faux serveur, sous Linux et Windows | — | S | Morceaux affichés avant la fin ; annulation visible côté serveur ; comportement avec proxy connu |
| **1. Cœur** | Fiches, trois formats, SSE, modèles, budget, règles d'envoi | — | L | Flux coupés à chaque octet, erreurs, clé ambiguë, aucune limite sans demande. Aucun nom de modèle requis |
| **2. Secrets** | Trousseaux, mode session, masquage | — | M | Une fausse clé est introuvable dans données, journaux, exports et synchronisation |
| **3. Réglages et accord** | Page Max, premier envoi, sites exclus, compteur, coupure | 1, 2 | M | Coller une clé valide suffit ; Max éteint n'émet aucune requête |
| **4. Ask on Page** | Question, flux, citations, résumé | 0, 3 | L | Citation retrouvée ; page privée ou sensible refusée avant lecture ; annulation |
| **5. Petites tâches** | Tidy Tabs, titres, noms de groupes, téléchargements | 3 | M | Chaque panne laisse un résultat valide ; tout s'annule ; rangement automatique sans appel |
| **Bêta 1** | Lots 0 à 5, avec Anthropic, OpenAI, Mistral, OpenRouter et local | | | Textes publics de la bêta à jour |
| **6. Barre de commande** | Réponse en flux | 4 | S | Entrée seule lance toujours la recherche |
| **7. Aperçus** | Maj + survol, chargement sans cookies, carte | 3 | M | Aucun cookie ; adresses privées refusées, y compris après redirection ; secours sans IA |
| **8. Comparer** | Deux panneaux | 4 | S | Les deux sites sont nommés ; si l'un est exclu, rien ne part |
| **9. Notify Me** | Condition libre | 3 | M | Aucun appel si la page n'a pas changé ; preuve exigée |
| **Bêta 2** | Lots 6 à 9, avec Groq, DeepSeek, xAI, puis Gemini selon la décision | | | |
| **10. Autour de la page** | Expliquer la sélection, résumé dans le Reader, traduction d'un passage par le modèle, PDF et images | 4 | L | Seul le passage choisi part ; la traduction locale reste le choix par défaut ; un format que le modèle ne lit pas est dit avant l'envoi |
| **11. Ouvrir et chercher** | Instant Links, recherche web citée, Bibliothèque en phrases | 6 | L | La liste est montrée avant d'ouvrir ; le prix de la recherche est compté ; la recherche dans la Bibliothèque reste locale |
| **12. Espaces et Boosts** | Boost depuis une phrase, reprendre ce Space, dossier vers Easel | 4, 5 | L | Aucun `url()`, `@import` ni script dans un Boost proposé ; tout s'annule ; citations par page |
| **Bêta 3** | Lots 10 à 12 | | | |
| **13. Sortie** | Français, accessibilité, textes publics, relecture de sécurité, essais réels | Tous | M | Liste du § 10 traitée ; coûts mesurés ajoutés à ce document |

Les lots 0, 1 et 2 peuvent avancer en parallèle.

**Tests communs**

- `swift test --package-path Packages/CraCore` pour les décisions.
- Faux fournisseur sur `localhost` : réponse normale, lente, coupée, refusée, 401, 429, 529, JSON invalide, redirection. Aucun test automatique n'utilise de vraie clé.
- `scripts/test-desktop-shell.sh` et `scripts/test-desktop-browser.sh` pour les parcours.
- Un jeu de pages piégées, avec instructions visibles et cachées. Critère : aucun effet hors de la réponse affichée.
- Essai manuel avec une vraie clé par fournisseur avant de l'annoncer comme pris en charge. Cet essai revient au propriétaire ou à une personne qu'il désigne.

**Prêt pour la sortie stable** quand : une installation neuve ne contacte aucun fournisseur ; aucune clé ne se trouve hors du trousseau ; chaque fonction a son secours ; le compteur est
cohérent avec les jetons du fournisseur ; les deux systèmes ont passé les parcours ; les textes publics sont exacts.

## 10. Textes qui deviennent faux ou incomplets

Le `CONTRIBUTING.md` de Cra exclut l'IA en ligne (l. 21) et dit « Nothing leaves the Mac » (l. 55). Le propriétaire de Yor a choisi autre chose pour Yor. Conséquences :

- ces règles restent vraies **pour Cra** ;
- Max est du code propre à Yor, éteint au départ, jamais proposé à Cra ;
- le dépôt de Yor contient ces fichiers hérités : il faut y ajouter une exception pour Yor, sans réécrire la position de Cra.

Numéros de ligne : `main` au 2 janvier 2027.

| Fichier et ligne | Aujourd'hui | À faire |
| --- | --- | --- |
| `README.md` 71, 107 | Tidy Tabs et Notify Me « with no AI » | « By rules; with your own model if you turn on Max » |
| `README.md` 118, 144 | Max prévu après la 1.0.0 | Décrire ce qui est livré |
| `README.md` 180 à 182 | Pas de compte ; liste des accès réseau au repos | Ajouter l'exception : Max, seulement si branché |
| `DesktopSettings.swift` 533 | « It works on this computer, without AI. » | Texte selon le mode |
| `fr.lproj/Localizable.strings` 3283 | « sans IA » | Idem |
| `docs/desktop-agents.md` 4 | « It runs no model and calls no AI service itself » | Limiter aux agents, renvoyer à Max |
| `docs/desktop-release-notes.md` 37 | « there are no AI features » | Nouvelle note ; garder l'ancienne si elle décrit une ancienne version |
| `docs/desktop-parity.md` 153, 311, 416, 504, 508, 509, 682 | IA absente, sans objet ou refusée en ligne | Mettre à jour à la livraison |
| `docs/windows-linux-plan.md` 13, 197 | Modèle local seulement | Clé personnelle ou modèle local |
| Commentaires : `Shell+Tidy.swift` 4, `MacOnly.swift` 25, `Shell+Watch.swift` 5 | Pas d'IA sur ce système | Mettre à jour avec le code |
| `CONTRIBUTING.md` 21, 55 ; `CLAUDE.md` 3 ; `docs/reviewing.md` 16, 17 | Pas d'IA en ligne, rien ne sort du Mac | Exception pour Yor |
| `.github/ISSUE_TEMPLATE/feature_request.yml` 31 ; `.github/DISCUSSION_TEMPLATE/ideas.yml` 39 | Idem, pour Cra | Exception pour Yor |
| `SECURITY.md` | Ne parle pas de clés | Ajouter clé, injection et données envoyées |
| Site, `pages.py` 52, 160, 164 | Pas d'IA, pas d'Arc Max | Décrire Max |
| Site, `pages.py` 79, 94 | Réponse à « que transmet Yor sur moi ? » | Ajouter Max |
| Site, `pages.py` 128, 129, 146, 151, 177, 182 | Comparatifs : Yor sans IA intégrée | « Avec votre clé » ; le prix de l'usage est à part |
| Site, `pages.py` 234, 238 | Confidentialité : Yor demande trois choses au réseau | Ajouter une section Max, en anglais et en français |
| Site, `data.py` 23, 49 | Tidy « sans IA » ; IA après la 1.0 | Mettre à jour |

**Restent vrais** : pas de compte, pas de statistiques d'usage, traduction sur l'ordinateur (`DesktopTranslation.swift` 230 et 297), médias et mesures de performance locaux.

Phrase publique proposée : « Yor n'envoie rien à une IA tant que vous n'avez pas branché la vôtre. Ensuite, chaque fonction vous montre ce qu'elle envoie et à qui. »

Ne pas écrire « IA privée », « gratuit » ni « rien ne quitte votre ordinateur » à propos de Max avec un fournisseur en ligne.

## 11. Questions pour le propriétaire

1. ~~Les huit éléments conviennent-ils ?~~ **Répondu le 2 janvier 2027 : tout, les dix idées du § 6.4 comprises.**
2. ~~Quels fournisseurs au départ ?~~ **Répondu : Claude, GPT, Mistral, OpenRouter et modèles locaux.**
3. ~~Gemini ?~~ **Répondu : plus tard**, après une relecture de ses conditions.
4. **Les fonctions automatiques restent-elles éteintes après l'ajout de la clé ?** Recommandation : oui, avec un choix clair pour chacune.
5. ~~Plafond de départ ?~~ **Répondu : aucun.** La personne met une alerte ou une limite si elle veut.
6. **Sans trousseau sous Linux, redemander la clé à chaque lancement ?** Recommandation : oui, pas de fichier en clair.
7. **Garder le nom « Max » ?** Recommandation : oui dans l'interface, connu des anciens utilisateurs d'Arc ; ne pas écrire « Arc Max » comme nom d'une fonction de Yor.
8. **Qui fait les essais avec de vraies clés ?** Recommandation : des clés réservées aux essais, avec un plafond bas chez chaque fournisseur, jamais placées dans le dépôt.

## 12. Limites de cet audit

- Aucun appel réel à un fournisseur : formats, délais, qualité et consommation restent à essayer.
- Les pages d'aide d'Arc et de Brave ont refusé la lecture ; `arc.net/max` affiche désormais un adieu. Ces points viennent d'extraits, d'articles ou de nos mesures.
- Peu d'avis publics sur chaque fonction de Max ; leurs conclusions ne sont pas statistiques.
- Le tableau des navigateurs s'appuie surtout sur des extraits ; « Non trouvé » ne veut pas dire « n'existe pas ».
- Prix et conditions changent : les relire au début du lot 1 et avant la sortie.

## Sources

Consultées le 2 janvier 2027.

**Arc**

1. https://tidbits.com/2023/10/06/arc-web-browser-introduces-focused-ai-features/
2. https://tidbits.com/2024/02/15/arc-gains-instant-links-tab-grouping-and-arc-search-iphone-app/
3. https://browsercompany.substack.com/p/letter-to-arc-members-2025
4. https://resources.arc.net/hc/en-us/articles/20498293324823 (extrait)
5. https://www.elevenforum.com/t/arc-browser-is-sunsetting-on-december-22-2026.50333/latest (copie du message d'Arc)
6. https://techcrunch.com/2026/10/22/arc-browser-sunsets-december-22-as-the-browser-company-doubles-down-on-dia/
7. https://siliconangle.com/2026/12/22/the-browser-company-kills-off-arc-despite-attracting-a-cult-following/
8. https://hulry.com/arc-max-ai-review/
9. https://resources.arc.net/hc/en-us/articles/19335160678679 et https://www.trustpilot.com/review/arc.net (extraits)
10. https://arc.net/privacy

**Navigateurs**

11. https://techcrunch.com/2025/08/06/the-browser-company-launches-a-20-monthly-subscription-for-its-ai-powered-browser (extrait)
12. https://www.windowsmode.com/dia-browser-for-windows/ (extrait)
13. https://techcrunch.com/2025/10/02/perplexitys-comet-ai-browser-now-free-max-users-get-new-background-assistant/ (extrait)
14. https://brave.com/blog/comet-prompt-injection/
15. https://blogs.windows.com/msedgedev/2026/05/13/new-updates-to-edge-across-desktop-and-mobile/
16. https://brave.com/blog/byom-nightly/ (extrait)
17. https://brave.com/blog/ai-browsing/ (extrait)
18. https://www.ghacks.net/2026/01/15/opera-one-adds-color-coded-tab-islands-and-rebuilds-its-browser-ai/ et https://blogs.opera.com/news/?p=4738 (extraits)
19. https://www.theregister.com/2026/02/03/firefox_ai_kill_switch/ (extrait)
20. https://support.mozilla.org/en-US/kb/smart-window-models et https://support.mozilla.org/en-US/kb/smart-window-byom (extraits)
21. https://github.com/Darsh-A/Ai-TabGroups-ZenBrowser (extrait)
22. https://vivaldi.com/blog/keep-exploring/ et https://www.theregister.com/2026/01/29/vivaldi_release_ai/ (extraits)

**Fournisseurs**

23. https://platform.claude.com/docs/en/about-claude/pricing
24. https://platform.claude.com/docs/en/api/models/list
25. https://platform.claude.com/docs/en/build-with-claude/structured-outputs
26. https://developers.openai.com/api/docs/pricing
27. https://developers.openai.com/api/docs/guides/your-data
28. https://developers.openai.com/api/docs/guides/structured-outputs
29. https://docs.mistral.ai/inference/pricing
30. https://docs.mistral.ai/api/endpoint/models
31. https://docs.mistral.ai/capabilities/structured_output/custom
32. https://aistudio.google.com/docs/pricing
33. https://aistudio.google.com/docs/openai
34. https://aistudio.google.com/docs/api-key
35. https://aistudio.google.com/docs/terms
36. https://openrouter.ai/docs/api/reference/overview et https://openrouter.ai/docs/guides/overview/models
37. https://openrouter.ai/docs/guides/overview/auth/oauth
38. https://openrouter.ai/docs/guides/privacy/data-collection
39. https://console.groq.com/docs/models
40. https://console.groq.com/docs/structured-outputs
41. https://console.groq.com/docs/your-data
42. https://api-docs.deepseek.com/quick_start/pricing
43. https://docs.grok.com/docs/models
44. https://docs.grok.com/developers/model-capabilities/text/structured-outputs
45. https://docs.grok.com/developers/faq/security
46. https://docs.ollama.com/api/openai-compatibility
47. https://docs.ollama.com/capabilities/structured-outputs
48. https://docs.ollama.com/context-length
49. https://lmstudio.ai/docs/developer/openai-compat
50. https://lmstudio.ai/docs/developer/openai-compat/structured-output
51. https://privacy.claude.com/en/articles/7996868-is-my-data-used-for-model-training
52. https://privacy.claude.com/en/articles/7996866-how-long-do-you-store-my-organization-s-data
53. https://help.mistral.ai/en/articles/347617-do-you-use-my-user-data-to-train-your-artificial-intelligence-models
54. https://help.mistral.ai/en/articles/455207-can-i-opt-out-of-my-input-or-output-data-being-used-for-training
55. https://cdn.deepseek.com/policies/en-US/deepseek-privacy-policy-2025-02-14.html (extrait)
56. https://openrouter.ai/docs/guides/features/guardrails/secret-formats (extrait)

**Sécurité et droit**

57. https://genai.owasp.org/llm2026/llm012026-prompt-injection/ et https://cheatsheetseries.owasp.org/cheatsheets/LLM_Prompt_Injection_Prevention_Cheat_Sheet.html (extraits)
58. https://donneespersonnelles.fr/article-2-rgpd (extrait)
