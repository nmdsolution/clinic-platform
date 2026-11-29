/**
 * Point d'entrée du module Tableau de bord - Fondation Médicale FASSE.
 * Les données viennent des datasets SQL de grille/tableau_de_bord_datasets.sql,
 * évalués par l'API reportingrest d'OpenMRS.
 */
import { getAsyncLifecycle } from '@openmrs/esm-framework';
import { injecterStylesGlobaux } from './styles-globaux';
import { installerCorrectifsGlobaux } from './correctifs-globaux';

const moduleName = '@face/esm-tableau-de-bord-app';

const options = {
  featureName: 'tableau-de-bord',
  moduleName,
};

// eslint-disable-next-line @typescript-eslint/no-explicit-any
export const importTranslation = (require as any).context('../translations', false, /.json$/, 'lazy');

/**
 * Corrections d'affichage des modules officiels (voir styles-globaux.ts).
 * Les traductions françaises des modules officiels ne sont plus appliquées ici : elles sont dans
 * frontend/traductions-fr.json, injectées dans la configuration comme « Translation overrides ».
 */
export function startupApp() {
  injecterStylesGlobaux();
  // Refus « non payé » en français, lot vide masqué, statuts traduits, renouvellements à 0 (voir correctifs-globaux.ts)
  installerCorrectifsGlobaux();
}

/** Pharmacie : bandeau « Non payé » dans les actions de la prescription (prescription-action-button-slot) */
export const paiementBanniere = getAsyncLifecycle(() => import('./derogations/paiement-banniere.component'), options);

/** Tableau de bord : /openmrs/spa/tableau-de-bord */
export const root = getAsyncLifecycle(() => import('./root.component'), options);

/** Modules structurés comme « Gestion des Stocks » (menu à gauche, en-tête, contenu) */
export const patientsModule = getAsyncLifecycle(() => import('./modules/patients-module.component'), options);
export const medicamentsModule = getAsyncLifecycle(() => import('./modules/medicaments-module.component'), options);
export const ventesModule = getAsyncLifecycle(() => import('./modules/ventes-module.component'), options);

/** Barre des modules dans l'en-tête (top-nav-info-slot), à la manière de Dolibarr */
export const barreModules = getAsyncLifecycle(() => import('./barre-modules/barre-modules.component'), options);

/** Assistant IA (Gemini via la passerelle) : bouton dans la barre du haut */
export const assistantBouton = getAsyncLifecycle(() => import('./assistant/assistant-bouton.component'), options);
