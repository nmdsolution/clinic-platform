import React, { useEffect, useState } from 'react';
import { InlineNotification } from '@carbon/react';
import { openmrsFetch } from '@openmrs/esm-framework';

interface Situation {
  etat: 'CONTROLE_INACTIF' | 'SANS_FACTURE' | 'PAYE' | 'EXEMPTE' | 'DEROGATION' | 'A_PAYER';
  montant?: number;
  facture?: string;
  acte?: string;
  message?: string;
}

interface Props {
  /** Passé par la pharmacie à prescription-action-button-slot : { request: MedicationRequest, … } */
  medicationRequestBundle?: { request?: { id?: string } };
}

/**
 * Pharmacie : dès l'ouverture d'une prescription, bandeau rouge si elle n'est pas payée.
 * Le serveur (module hgest) refuse de toute façon la délivrance ; le bandeau évite d'essayer.
 */
const PaiementBanniere: React.FC<Props> = ({ medicationRequestBundle }) => {
  const commande = medicationRequestBundle?.request?.id;
  const [s, setS] = useState<Situation | null>(null);
  useEffect(() => {
    if (!commande) {
      return;
    }
    let actif = true;
    const lire = () =>
      openmrsFetch<Situation>(`/ws/rest/v1/hgest/paiement/${commande}`)
        .then((r) => actif && setS(r.data))
        .catch(() => actif && setS(null));
    lire();
    // Après un encaissement ou une dérogation, le bandeau disparaît sans recharger la page
    const minuterie = window.setInterval(lire, 30000);
    return () => {
      actif = false;
      window.clearInterval(minuterie);
    };
  }, [commande]);
  if (!s || s.etat !== 'A_PAYER') {
    return null;
  }
  const montant = s.montant != null ? ` (${new Intl.NumberFormat('fr-FR').format(s.montant)} FCFA, facture ${s.facture})` : '';
  return (
    <div style={{ flexBasis: '100%', marginBottom: '0.5rem' }}>
      <InlineNotification
        kind="error"
        lowContrast
        hideCloseButton
        title="Non payé"
        subtitle={`${s.acte ?? 'Cette prescription'}${montant} : encaisser à la caisse ou demander une dérogation (Ventes › Dérogations).`}
      />
    </div>
  );
};

export default PaiementBanniere;
