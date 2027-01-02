import Foundation

extension DesktopMax {
    /// What Max does. The raw value is the name in max.json and in the counter.
    public enum Feature: String, Codable, CaseIterable, Sendable, CodingKeyRepresentable {
        case ask, compare, explain, files, previews, tidyTabs, answer, webSearch, instantLinks, library, resume, easel, boost, translate
        // These send without a gesture of the person's each time.
        case titles, groupNames, downloads, notify

        /// Off until the person turns it on, even with a key: it sends without being asked each time.
        public var isAutomatic: Bool { [.titles, .groupNames, .downloads, .notify].contains(self) }

        public var title: String {
            switch self {
            case .ask: L10n.desktop("Ask about the page")
            case .compare: L10n.desktop("Compare two panes")
            case .explain: L10n.desktop("Explain the selection")
            case .files: L10n.desktop("Ask about a PDF or a picture")
            case .previews: L10n.desktop("Preview a link")
            case .tidyTabs: L10n.desktop("Tidy tabs with the model")
            case .answer: L10n.desktop("Answer in the command bar")
            case .webSearch: L10n.desktop("Search the web and cite it")
            case .instantLinks: L10n.desktop("Instant Links")
            case .library: L10n.desktop("Search the Library in sentences")
            case .resume: L10n.desktop("Where was I?")
            case .easel: L10n.desktop("Folder to Easel")
            case .boost: L10n.desktop("Boost from a sentence")
            case .translate: L10n.desktop("Translate a passage with the model")
            case .titles: L10n.desktop("Shorten pinned tabs’ titles")
            case .groupNames: L10n.desktop("Name tab groups")
            case .downloads: L10n.desktop("Rename downloads")
            case .notify: L10n.desktop("Watch a page with the model")
            }
        }
        /// What goes to the model, all of it: under the switch, and in the question before the first time.
        public var sends: String {
            switch self {
            case .ask: L10n.desktop("your question, the page’s title, site and visible text, and the questions before on this page")
            case .compare: L10n.desktop("your question, and the titles, sites and visible text of the two pages")
            case .explain: L10n.desktop("the passage you selected, and the page’s title and site")
            case .files: L10n.desktop("your question, and the whole PDF or picture")
            case .previews: L10n.desktop("the title and the start of the linked page, loaded without your cookies")
            case .tidyTabs: L10n.desktop("the titles of the tabs to tidy, and the names of the groups there")
            case .answer: L10n.desktop("your question alone")
            case .webSearch: L10n.desktop("your question; the provider searches the web with it")
            case .instantLinks: L10n.desktop("what you typed")
            case .library: L10n.desktop("your sentence; the search stays on this computer")
            case .resume: L10n.desktop("the titles and sites of the space’s tabs")
            case .easel: L10n.desktop("the titles, sites and visible text of the folder’s open pages")
            case .boost: L10n.desktop("your sentence, and the names of the page’s parts, without its text")
            case .translate: L10n.desktop("the passage you selected")
            case .titles: L10n.desktop("the title and site of a tab you pin")
            case .groupNames: L10n.desktop("the titles and sites of the group’s tabs")
            case .downloads: L10n.desktop("the file’s name, and the title and site of the tab it came from; never what is in the file")
            case .notify: L10n.desktop("what you wait for, and the lines of the page that changed")
            }
        }
        /// Whether what it sends is of a page, which the rules on pages then hold for.
        public var readsPages: Bool { ![.answer, .webSearch, .instantLinks, .library].contains(self) }
        /// Questions about long texts may go to the strong model when the person asks for it.
        public var offersStrong: Bool { [.ask, .compare, .files, .easel].contains(self) }
    }

    // MARK: max.json

    /// What the person chose, on this computer only: never in settings.json, which is synced and where Arc's switches are imported
    /// (`tidyTabs` and the others are on by default there). The key isn't here: it is in the keyring.
    public struct State: Codable, Equatable, Sendable {
        /// The switch over everything.
        public var on = false
        public var provider: Provider?
        /// The address of `.local`, and only its.
        public var localBase: String?
        /// Whether `.local`'s server has a key in the keyring.
        public var localKey = false
        /// The key was refused: nothing more goes out until there is another.
        public var paused = false
        public var fast: Model?, strong: Model?
        /// What the person answered yes to, for the provider it was asked about.
        public var agreed: [Feature: Provider] = [:]
        public var turnedOff: Set<Feature> = []
        public var turnedOn: Set<Feature> = []
        /// Sites nothing is sent from, with their subdomains.
        public var excluded: [String] = []
        /// Dollars a month. Both are nil until the person says otherwise: Yor sets no limit, nor suggests one.
        public var alert: Double?, limit: Double?
        /// The month ("2027-01") the alert was told in, and for which amount.
        public var alerted: String?
        public var uses: [Use] = []

        public init() {}

        enum CodingKeys: String, CodingKey { case on, provider, localBase, localKey, paused, fast, strong, agreed, turnedOff, turnedOn, excluded, alert, limit, alerted, uses }
        /// Field by field: a feature a later Yor knows, or one that is gone, loses itself and not the rest. What can't be read is never a yes.
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            func read<T: Decodable>(_ key: CodingKeys, _ type: T.Type = T.self) -> T? { try? c.decodeIfPresent(T.self, forKey: key) }
            on = read(.on) ?? false
            provider = read(.provider)
            localBase = read(.localBase)
            localKey = read(.localKey) ?? false
            paused = read(.paused) ?? false
            fast = read(.fast)
            strong = read(.strong)
            agreed = (read(.agreed, [String: String].self) ?? [:]).reduce(into: [:]) { all, each in
                if let feature = Feature(rawValue: each.key), let provider = Provider(rawValue: each.value) { all[feature] = provider }
            }
            turnedOff = Set((read(.turnedOff, [String].self) ?? []).compactMap(Feature.init))
            turnedOn = Set((read(.turnedOn, [String].self) ?? []).compactMap(Feature.init))
            excluded = (read(.excluded, [String].self) ?? []).compactMap(DesktopMax.site)
            alert = read(.alert, Double.self).flatMap(DesktopMax.amount)
            limit = read(.limit, Double.self).flatMap(DesktopMax.amount)
            alerted = read(.alerted)
            uses = read(.uses, [Lossy<Use>].self)?.compactMap(\.value) ?? []
        }
        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(on, forKey: .on)
            try c.encodeIfPresent(provider, forKey: .provider)
            try c.encodeIfPresent(localBase, forKey: .localBase)
            try c.encode(localKey, forKey: .localKey)
            try c.encode(paused, forKey: .paused)
            try c.encodeIfPresent(fast, forKey: .fast)
            try c.encodeIfPresent(strong, forKey: .strong)
            try c.encode(Dictionary(uniqueKeysWithValues: agreed.map { ($0.key.rawValue, $0.value.rawValue) }), forKey: .agreed)
            try c.encode(turnedOff.map(\.rawValue).sorted(), forKey: .turnedOff)
            try c.encode(turnedOn.map(\.rawValue).sorted(), forKey: .turnedOn)
            try c.encode(excluded, forKey: .excluded)
            try c.encodeIfPresent(alert, forKey: .alert)
            try c.encodeIfPresent(limit, forKey: .limit)
            try c.encodeIfPresent(alerted, forKey: .alerted)
            try c.encode(uses, forKey: .uses)
        }

        /// A model is there to answer.
        public var isConnected: Bool { provider != nil && fast != nil && account != nil }
        public var isReady: Bool { on && !paused && isConnected }
        public var account: Account? { provider.flatMap { Account($0, localBase: localBase, hasKey: localKey) } }

        /// Whether the interface shows `feature`: nothing of Max's is seen before a model is there.
        public func offers(_ feature: Feature) -> Bool {
            guard isReady, feature.isAutomatic ? turnedOn.contains(feature) : !turnedOff.contains(feature) else { return false }
            guard let model = fast else { return false }
            switch feature {
            case .files: return model.images || model.pdf
            case .webSearch: return model.webSearch
            default: return true
            }
        }
        /// Whether the person already agreed to what `feature` sends, to this provider. Another provider is another question.
        public func hasAgreed(_ feature: Feature) -> Bool { provider != nil && agreed[feature] == provider }

        public mutating func set(_ feature: Feature, on: Bool) {
            if feature.isAutomatic {
                // Its switch says what it sends: turning it on is the yes.
                if on { turnedOn.insert(feature); agreed[feature] = provider } else { turnedOn.remove(feature); agreed[feature] = nil }
            } else if on { turnedOff.remove(feature) } else { turnedOff.insert(feature); agreed[feature] = nil }
        }

        /// The key worked and these are its models. Another provider than before: every yes is asked again.
        public mutating func connect(_ provider: Provider, localBase: String? = nil, localKey: Bool = false, models: [Model]) {
            if self.provider != provider || self.localBase != localBase {
                agreed = [:]
                turnedOn = []
                (fast, strong) = (nil, nil)
            }
            (self.provider, self.localBase, self.localKey, paused, on) = (provider, localBase, localKey, false, true)
            // A choice made before stays while the model is there.
            func settled(_ now: Model?, _ role: Role) -> Model? { now.flatMap { now in models.first { $0.id == now.id } } ?? DesktopMax.model(role, in: models, provider: provider) }
            fast = settled(fast, .fast)
            strong = settled(strong, .strong)
        }
        public mutating func disconnect() {
            (on, provider, localBase, localKey, paused, fast, strong, agreed, turnedOn) = (false, nil, nil, false, false, nil, nil, [:], [])
        }
        public func model(_ role: Role) -> Model? { role == .strong ? strong ?? fast : fast }
    }

    /// One bad row of a list isn't the end of the others.
    struct Lossy<T: Decodable>: Decodable {
        let value: T?
        init(from decoder: Decoder) throws { value = try? T(from: decoder) }
    }

    // MARK: What is never sent

    /// Why nothing goes out. Decided before the page is read.
    public enum Refusal: Equatable, Sendable {
        case off, incognito, locked, notAWebPage, localNetwork, sensitiveSite, excluded, sensitiveFields

        public var message: String {
            switch self {
            case .off: L10n.desktop("Max is off.")
            case .incognito: L10n.desktop("Max sends nothing from an Incognito window.")
            case .locked: L10n.desktop("Max sends nothing from a locked space.")
            case .notAWebPage: L10n.desktop("Max only reads web pages.")
            case .localNetwork: L10n.desktop("Max sends nothing from your local network.")
            case .sensitiveSite: L10n.desktop("Max sends nothing from bank, health and government sites.")
            case .excluded: L10n.desktop("You asked Max to send nothing from this site.")
            case .sensitiveFields: L10n.desktop("This page asks for a password, a card or a code: Max doesn’t read it.")
            }
        }
    }

    /// Why a file isn't asked about.
    public enum DocumentProblem: Error, Equatable, Sendable {
        case unknown, tooBig, notRead
        public var message: String {
            switch self {
            case .unknown: L10n.desktop("Max can read a PDF or a PNG, JPEG, GIF or WebP picture.")
            case .tooBig: L10n.desktop("This file is too big for Max.")
            case .notRead: L10n.desktop("The model you chose can’t read this kind of file. Choose another in Settings.")
            }
        }
    }
    /// Where a page is. Its address alone decides, before a script of Yor's runs in it.
    public static func refusal(url: String?, incognito: Bool, locked: Bool, excluded: [String]) -> Refusal? {
        if incognito { return .incognito }
        if locked { return .locked }
        guard let url = url.flatMap(URL.init(string:)), ["http", "https"].contains(url.scheme?.lowercased()), var host = url.host()?.lowercased() else { return .notAWebPage }
        // "exemple.fr." is the same site.
        if host.hasSuffix(".") { host.removeLast() }
        guard LinkSummaryPolicy.isPublicHost(host) else { return .localNetwork }
        if isSensitive(host: host) { return .sensitiveSite }
        return excluded.contains { host == $0 || host.hasSuffix("." + $0) } ? .excluded : nil
    }

    /// "https://www.exemple.fr/page" and "exemple.fr" are the site "exemple.fr"; nil for what isn't one.
    public static func site(_ typed: String) -> String? {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !text.isEmpty, var host = URL(string: text.contains("://") ? text : "https://" + text)?.host()?.lowercased() else { return nil }
        if host.hasPrefix("www.") { host.removeFirst(4) }
        if host.hasSuffix(".") { host.removeLast() }
        return LinkSummaryPolicy.isPublicHost(host) ? host : nil
    }

    /// Banks, health and administrations. The list will never be whole: the question before the first time and the sites the person
    /// excludes are there for the rest.
    static func isSensitive(host: String) -> Bool {
        let host = host.hasSuffix(".") ? String(host.dropLast()) : host
        if sensitiveSites.contains(where: { host == $0 || host.hasSuffix("." + $0) }) { return true }
        // "gouv.fr", "gov", "gov.uk", "gob.es", "admin.ch": the state's own endings.
        let labels = host.split(separator: ".").map(String.init)
        if labels.suffix(2).contains(where: { ["gov", "gouv", "gob", "govt", "mil"].contains($0) }) { return true }
        // "mabanque.exemple.fr", "onlinebanking.exemple.com".
        return labels.dropLast().contains { label in
            label.split(separator: "-").contains { ["bank", "banque", "banking", "ebanking", "banca", "banco", "sparkasse", "mutuelle", "hospital", "hopital", "clinique"].contains($0) }
                || label.hasPrefix("mabanque") || label.hasSuffix("banking")
        }
    }
    private static let sensitiveSites: Set<String> = [
        // Banks, cards and payments.
        "credit-agricole.fr", "ca-paris.fr", "bnpparibas", "bnpparibas.net", "bnpparibas.com", "societegenerale.fr", "sg.fr", "labanquepostale.fr", "caisse-epargne.fr", "banquepopulaire.fr",
        "lcl.fr", "cic.fr", "creditmutuel.fr", "boursobank.com", "boursorama.com", "hellobank.fr", "fortuneo.fr", "monabanq.com", "ing.com", "ing.fr", "n26.com", "revolut.com", "qonto.com",
        "wise.com", "paypal.com", "lydia-app.com", "stripe.com", "americanexpress.com", "chase.com", "bankofamerica.com", "wellsfargo.com", "citi.com", "citibank.com", "capitalone.com",
        "usbank.com", "pnc.com", "schwab.com", "fidelity.com", "vanguard.com", "robinhood.com", "coinbase.com", "binance.com", "kraken.com", "barclays.co.uk", "barclays.com", "hsbc.com", "hsbc.co.uk",
        "hsbc.fr", "lloydsbank.com", "natwest.com", "santander.com", "santander.co.uk", "monzo.com", "starlingbank.com", "ubs.com", "postfinance.ch", "raiffeisen.ch", "kbc.be", "belfius.be",
        "deutsche-bank.de", "commerzbank.de", "dkb.de", "comdirect.de", "bbva.es", "caixabank.es", "intesasanpaolo.com", "unicredit.it", "rbc.com", "rbcroyalbank.com", "desjardins.com", "bmo.com",
        // Health.
        "ameli.fr", "doctolib.fr", "doctolib.de", "doctolib.it", "monespacesante.fr", "maiia.com", "qare.fr", "livi.fr", "mgen.fr", "harmonie-mutuelle.fr", "alan.com", "mychart.com", "mychart.org",
        "patientgateway.org", "kp.org", "kaiserpermanente.org", "teladoc.com", "zocdoc.com", "nhs.uk", "aptihealth.com", "betterhelp.com", "23andme.com",
        // Administrations and work, outside the state's endings.
        "caf.fr", "msa.fr", "urssaf.fr", "francetravail.fr", "pole-emploi.fr", "lassuranceretraite.fr", "info-retraite.fr", "ants.fr", "admin.ch", "belgium.be", "canada.ca", "europa.eu",
        "login.gov", "id.me", "turbotax.intuit.com",
    ]

    /// Runs alone in the page before anything of it is read: whether it has a field for a password, a card or a one-time code. The answer
    /// is a yes or a no, never what is in them.
    public static let sensitiveFieldsScript = #"""
    (() => {
      const secret = /^(current-password|new-password|one-time-code|cc-(number|csc|exp|exp-month|exp-year|name|given-name|family-name|type))$/;
      const named = /(passw|mot_?de_?passe|cvv|cvc|card_?-?number|cardnumber|numero_?carte|\botp\b|one_?-?time_?-?code|2fa|totp)/i;
      let work = 0;
      const look = root => {
        for (const e of root.querySelectorAll('input')) {
          if (e.type === 'password') return true;
          if (e.type === 'hidden' || e.type === 'submit' || e.type === 'button' || e.type === 'checkbox' || e.type === 'radio') continue;
          if ((e.getAttribute('autocomplete') || '').toLowerCase().split(/\s+/).some(t => secret.test(t))) return true;
          if (named.test(e.name || '') || named.test(e.id || '')) return true;
        }
        // A page too large to be looked at whole isn't read.
        for (const e of root.querySelectorAll('*')) if (++work > 200000 || (e.shadowRoot && look(e.shadowRoot))) return true;
        return false;
      };
      return look(document) ? 'sensitive' : 'plain';
    })()
    """#
    /// No answer is a no: a page that can't be looked at isn't read.
    public static func refusal(fields answer: String?) -> Refusal? { answer?.trimmingCharacters(in: CharacterSet(charactersIn: "\" \n")) == "plain" ? nil : .sensitiveFields }

    /// The site of an address, all a model ever gets of it.
    public static func domain(_ url: String?) -> String {
        guard let host = url.flatMap(URL.init(string:))?.host()?.lowercased() else { return "" }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
