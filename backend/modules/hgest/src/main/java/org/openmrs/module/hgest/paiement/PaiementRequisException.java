package org.openmrs.module.hgest.paiement;

import org.openmrs.api.APIException;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ResponseStatus;

/**
 * Délivrance ou prélèvement refusé : l'acte n'est pas payé et aucune dérogation n'existe.
 * Refus métier, pas panne : l'API REST le renvoie en 400 avec le message, et non en 500
 * (BaseRestController lit @ResponseStatus de l'exception).
 */
@ResponseStatus(value = HttpStatus.BAD_REQUEST, reason = "")
public class PaiementRequisException extends APIException {

	private static final long serialVersionUID = 1L;

	public PaiementRequisException(String message) {
		super(message);
	}
}
