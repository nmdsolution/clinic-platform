/**
 * Corrections de comportement des modules officiels, installées une fois au démarrage
 * (sans modifier ces modules) :
 *  1. Refus « non payé » du serveur (délivrance 422, prélèvement 400) : notification en français
 *     avec le message du serveur, au lieu de « Server responded with 422… check err.responseBody ».
 *  2. Stock à la délivrance : la ligne de lot vide (« Lot : - , Quantité 0 ») que l'API ajoute pour le
 *     lieu de délivrance (emptyBatch=1) est retirée quand un vrai lot est disponible.
 *  3. Textes restés en anglais parce que les modules les affichent sans traduction (statuts de facture,
 *     sexe) : remplacés à l'affichage, uniquement quand le texte entier d'un élément correspond.
 *  4. Ordonnance : « Renouvellements » vaut 0 par défaut au lieu d'un champ vide obligatoire.
 */
import { showSnackbar } from '@openmrs/esm-framework';

const TEXTES: Record<string, string> = {
  PENDING: 'En attente',
  POSTED: 'Finalisée',
  PAID: 'Payée',
  EXEMPTED: 'Exonérée',
  CANCELLED: 'Annulée',
  ADJUSTED: 'Ajustée',
  CREDITED: 'Avoir',
  Male: 'Homme',
  Female: 'Femme',
};

const REFUS_PAIEMENT = /n'est pas payé|n’est pas payé/;

/** Heure du dernier refus « non payé » affiché par nous : l'alerte technique du module qui suit est masquée. */
let dernierRefus = 0;

/**
 * Après un refus « non payé », le module officiel (labo, pharmacie) affiche aussi sa propre alerte
 * « Server responded with 400… for url …/fulfillerdetails » : doublon technique, masqué.
 */
function masquerAlerteTechnique(el: Element): void {
  if (Date.now() - dernierRefus > 10000) {
    return;
  }
  const texte = el.textContent ?? '';
  if (/Server responded with/.test(texte) && /fulfillerdetails|MedicationDispense/.test(texte)) {
    const bloc = el.closest(
      '.cds--inline-notification, .cds--toast-notification, .cds--actionable-notification, [class*="snackbar"]',
    );
    (bloc as HTMLElement | null)?.style.setProperty('display', 'none');
  }
}

function messageDuServeur(corps: unknown): string | null {
  if (!corps || typeof corps !== 'object') {
    return null;
  }
  // FHIR : OperationOutcome.issue[].diagnostics ; REST : error.message
  const c = corps as { issue?: Array<{ diagnostics?: string }>; error?: { message?: string } };
  const texte = c.issue?.map((i) => i.diagnostics).find(Boolean) ?? c.error?.message ?? null;
  return texte ? texte.replace(/^\[|\]$/g, '').trim() : null;
}

/** statusText n'accepte que l'ISO-8859-1 : on garde les accents et « », on remplace le reste. */
function enLatin1(texte: string): string {
  return texte.replace(/[’‘]/g, "'").replace(/[^\x20-\x7E\xA0-\xFF]/g, ' ');
}

function installerFetch(): void {
  const w = window as Window & { __hgestFetch?: boolean };
  if (w.__hgestFetch) {
    return;
  }
  w.__hgestFetch = true;
  const fetchOriginal = window.fetch.bind(window);

  window.fetch = async (entree: RequestInfo | URL, init?: RequestInit): Promise<Response> => {
    const reponse = await fetchOriginal(entree, init);
    const url = typeof entree === 'string' ? entree : entree instanceof URL ? entree.href : entree.url;
    try {
      if (!reponse.ok && /MedicationDispense|\/fulfillerdetails/.test(url)) {
        const corps = await reponse.clone().json().catch(() => null);
        const message = messageDuServeur(corps);
        if (message && REFUS_PAIEMENT.test(message)) {
          dernierRefus = Date.now();
          showSnackbar({
            kind: 'error',
            isLowContrast: false,
            title: /MedicationDispense/.test(url) ? 'Délivrance refusée : non payé' : 'Prélèvement refusé : non payé',
            subtitle: message,
            timeoutInMs: 20000,
          });
          // Le module officiel affiche « Server responded with <code> (<statusText>)… » : on y met le message
          return new Response(JSON.stringify(corps), {
            status: reponse.status,
            statusText: enLatin1(message),
            headers: reponse.headers,
          });
        }
      }
      if (reponse.ok && /stockmanagement\/stockiteminventory/.test(url) && /emptyBatch=1/.test(url)) {
        const corps = await reponse.clone().json();
        const lignes: Array<{ stockBatchUuid?: string | null; quantity?: number }> = corps?.results ?? [];
        const avecLot = lignes.some((l) => l.stockBatchUuid && Number(l.quantity) > 0);
        if (avecLot) {
          const filtrees = lignes.filter((l) => l.stockBatchUuid || Number(l.quantity) > 0);
          if (filtrees.length !== lignes.length) {
            return new Response(JSON.stringify({ ...corps, results: filtrees }), {
              status: reponse.status,
              statusText: reponse.statusText,
              headers: reponse.headers,
            });
          }
        }
      }
    } catch {
      // En cas de doute, la réponse d'origine
    }
    return reponse;
  };
}

function traduireNoeud(noeud: Node): void {
  if (noeud.nodeType === Node.TEXT_NODE) {
    const brut = noeud.nodeValue ?? '';
    const traduit = TEXTES[brut.trim()];
    if (traduit && noeud.parentElement && !noeud.parentElement.closest('input, textarea, select, [contenteditable]')) {
      noeud.nodeValue = brut.replace(brut.trim(), traduit);
    }
    return;
  }
  if (noeud.nodeType === Node.ELEMENT_NODE) {
    const marcheur = document.createTreeWalker(noeud, NodeFilter.SHOW_TEXT);
    let n = marcheur.nextNode();
    while (n) {
      traduireNoeud(n);
      n = marcheur.nextNode();
    }
    const el = noeud as Element;
    masquerAlerteTechnique(el);
    const champs: Array<HTMLInputElement> = el.matches?.('input#prescriptionRefills')
      ? [el as HTMLInputElement]
      : Array.from(el.querySelectorAll?.('input#prescriptionRefills') ?? []);
    champs.forEach(renouvellementsParDefaut);
  }
}

/** Champ contrôlé par React : valeur posée par le setter natif puis événement « input ». */
function renouvellementsParDefaut(champ: HTMLInputElement): void {
  if (champ.dataset.hgestDefaut || champ.value !== '') {
    return;
  }
  champ.dataset.hgestDefaut = '1';
  const setter = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value')?.set;
  setter?.call(champ, '0');
  champ.dispatchEvent(new Event('input', { bubbles: true }));
}

function installerObservateur(): void {
  const observateur = new MutationObserver((mutations) => {
    for (const m of mutations) {
      if (m.type === 'characterData') {
        traduireNoeud(m.target);
      } else {
        m.addedNodes.forEach(traduireNoeud);
      }
    }
  });
  observateur.observe(document.body, { childList: true, subtree: true, characterData: true });
  traduireNoeud(document.body);
}

export function installerCorrectifsGlobaux(): void {
  installerFetch();
  if (document.body) {
    installerObservateur();
  } else {
    document.addEventListener('DOMContentLoaded', installerObservateur, { once: true });
  }
}
