package org.openmrs.module.hgest.facturation;

import java.util.Comparator;
import java.util.List;
import java.util.Objects;
import java.util.function.Supplier;

import org.openmrs.Encounter;
import org.openmrs.Order;
import org.openmrs.api.context.Context;
import org.openmrs.module.billing.api.BillService;
import org.openmrs.module.billing.api.billing.BillingResult;
import org.openmrs.module.billing.api.model.Bill;
import org.openmrs.module.billing.api.model.BillLineItem;
import org.openmrs.module.billing.api.model.BillStatus;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Une facture par visite : une ordonnance ou un examen s'ajoute à la facture encore en attente
 * (PENDING) de la même visite. Une facture finalisée ou payée ne reçoit plus de lignes : l'acte
 * suivant ouvre alors une nouvelle facture de la visite, comme le fait le module billing.
 *
 * Le module billing traite chaque prescription dans son propre fil (Daemon.runInDaemonThread) :
 * un examen et un médicament signés ensemble arrivent en parallèle. Sans verrou, les deux fils lisent
 * la facture avec le même nombre de lignes et écrivent la même position (line_item_order) ; la liste
 * Hibernate indexée par cette colonne n'en garde alors qu'une, la facture ne peut plus être finalisée.
 * D'où : un seul ajout à la fois, la facture relue en base dans le verrou, position = dernière + 1.
 * saveBill est transactionnel et valide avant de rendre la main, donc avant la sortie du verrou.
 */
public final class FactureVisite {

	public static final String GP_ACTIF = "hgest.facturation.uneFactureParVisite";

	private static final Logger log = LoggerFactory.getLogger(FactureVisite.class);

	private static final Object VERROU = new Object();

	private FactureVisite() {
	}

	/**
	 * Ajoute la ligne à la facture en attente de la visite, ou crée une facture par {@code nouvelle}
	 * s'il n'y en a pas. Un seul appel à la fois pour tout le serveur (quelques prescriptions par minute).
	 */
	public static BillingResult facturer(BillService billService, BillLineItem ligne, Order order,
			Supplier<BillingResult> nouvelle) {
		synchronized (VERROU) {
			Bill facture = factureEnAttente(billService, order);
			if (facture == null) {
				return nouvelle.get();
			}
			return ajouter(billService, facture, ligne, order);
		}
	}

	/** La facture en attente la plus récente de la visite de la prescription, ou null. */
	public static Bill factureEnAttente(BillService billService, Order order) {
		String actif = Context.getAdministrationService().getGlobalProperty(GP_ACTIF, "true");
		if (!"true".equalsIgnoreCase(actif.trim())) {
			return null;
		}
		Encounter encounter = order.getEncounter();
		if (encounter == null || encounter.getVisit() == null || order.getPatient() == null) {
			return null;
		}
		Integer visitId = encounter.getVisit().getVisitId();
		List<Bill> factures = billService.getBillsByPatientUuid(order.getPatient().getUuid(), null);
		if (factures == null) {
			return null;
		}
		Bill facture = factures.stream()
				.filter(b -> !Boolean.TRUE.equals(b.getVoided()))
				.filter(b -> b.getStatus() == BillStatus.PENDING)
				.filter(b -> b.getVisit() != null && visitId.equals(b.getVisit().getVisitId()))
				.max(Comparator.comparing(Bill::getId))
				.orElse(null);
		if (facture == null) {
			return null;
		}
		// Relue en base : la session du fil a pu garder une version d'avant l'ajout d'un autre fil
		Context.refreshEntity(facture);
		return facture.getStatus() == BillStatus.PENDING && !Boolean.TRUE.equals(facture.getVoided()) ? facture : null;
	}

	/** Ajoute la ligne en dernière position et enregistre la facture. */
	static BillingResult ajouter(BillService billService, Bill facture, BillLineItem ligne, Order order) {
		int derniere = facture.getLineItems() == null ? -1
				: facture.getLineItems().stream().filter(Objects::nonNull).map(BillLineItem::getLineItemOrder)
						.filter(Objects::nonNull).max(Integer::compare).orElse(-1);
		facture.addLineItem(ligne);
		ligne.setLineItemOrder(derniere + 1);
		Bill enregistree = billService.saveBill(facture);
		log.info("Prescription {} ajoutée à la facture {} (position {})", order.getUuid(), enregistree.getUuid(),
				derniere + 1);
		return BillingResult.updated(enregistree);
	}
}
