package org.openmrs.module.hgest.facturation;

import org.openmrs.Order;
import org.openmrs.Patient;
import org.openmrs.module.billing.api.billing.BillingResult;
import org.openmrs.module.billing.api.billing.impl.TestOrderBillingStrategy;
import org.openmrs.module.billing.api.model.BillLineItem;

/** Examens : comme FactureVisiteDrugOrderStrategy, avec le prix du service facturable de l'examen. */
public class FactureVisiteTestOrderStrategy extends TestOrderBillingStrategy {

	@Override
	public int getOrder() {
		return 0;
	}

	@Override
	protected BillingResult createBill(Patient patient, BillLineItem lineItem, Order order) {
		return FactureVisite.facturer(billService, lineItem, order, () -> super.createBill(patient, lineItem, order));
	}
}
