-- Correctifs du retest du 27/11/2026 (patient TEST 1000EFK, facture 0025-7). Appliqué après sauvegarde.
SET NAMES utf8mb4;

-- 1. Facture 0025-7 : l'examen (ligne 27) et la Ceftriaxone (ligne 28) avaient la même position 1,
--    ajoutées en parallèle ; Hibernate n'en chargeait qu'une. La Ceftriaxone passe en position 2.
UPDATE cashier_bill_line_item SET line_item_order = 2
 WHERE bill_line_item_id = 28 AND bill_id = 25 AND line_item_order = 1;

-- 2. Type de commande « Demande d'examen » : apostrophe typographique, que le panneau du labo
--    n'échappe pas en « &#39; ».
UPDATE order_type SET name = 'Demande d’examen' WHERE uuid = '52a447d3-a64a-11e3-9aeb-50e549534c5e';

-- 3. Unités des signes vitaux en français
UPDATE concept_numeric cn JOIN concept c ON c.concept_id = cn.concept_id SET cn.units = 'batt/min'
 WHERE cn.concept_id = 4182 AND cn.units = 'beats/min'; -- Pulse
UPDATE concept_numeric cn JOIN concept c ON c.concept_id = cn.concept_id SET cn.units = 'resp/min'
 WHERE cn.concept_id = 4184 AND cn.units = 'breaths/min'; -- Respiratory rate

-- 4. Dataset Impayés (…b011) : ajoute facture_uuid (clic sur la ligne = ouvrir la facture)
UPDATE serialized_object SET serialized_data = '<org.openmrs.module.reporting.dataset.definition.SqlDataSetDefinition id="1" uuid="0f7a0000-c1c0-4000-8000-00000000b011" retired="false">
  <name>Tableau de bord - Impayés</name>
  <description>Factures non soldées, avec le reste à payer</description>
  <creator id="2" uuid="82f18b44-6814-11e8-923f-e9a88dcb533f"/>
  <dateCreated id="3">2026-11-11 15:00:00 UTC</dateCreated>
  <parameters id="5"/>
  <sqlQuery>SELECT p.uuid AS uuid,
       b.receipt_number AS facture,
       b.uuid AS facture_uuid,
       DATE_FORMAT(b.date_created, &apos;%Y-%m-%d&apos;) AS date_facture,
       DATEDIFF(CURDATE(), b.date_created) AS jours,
       pi.identifier AS dossier,
       CONCAT(pn.family_name, &apos; &apos;, pn.given_name) AS patient,
       tel.value AS telephone,
       (SELECT COALESCE(SUM(li.price * li.quantity), 0) FROM cashier_bill_line_item li WHERE li.bill_id = b.bill_id AND li.voided = 0) AS total,
       (SELECT COALESCE(SUM(bp.amount), 0) FROM cashier_bill_payment bp WHERE bp.bill_id = b.bill_id AND bp.voided = 0) AS paye,
       (SELECT COALESCE(SUM(li.price * li.quantity), 0) FROM cashier_bill_line_item li WHERE li.bill_id = b.bill_id AND li.voided = 0) - (SELECT COALESCE(SUM(bp.amount), 0) FROM cashier_bill_payment bp WHERE bp.bill_id = b.bill_id AND bp.voided = 0) AS reste
FROM cashier_bill b
JOIN person p ON p.person_id = b.patient_id
LEFT JOIN person_name pn ON pn.person_id = p.person_id AND pn.preferred = 1 AND pn.voided = 0
LEFT JOIN patient_identifier pi ON pi.patient_id = b.patient_id AND pi.preferred = 1 AND pi.voided = 0
LEFT JOIN person_attribute tel ON tel.person_id = p.person_id AND tel.voided = 0
     AND tel.person_attribute_type_id = (SELECT person_attribute_type_id FROM person_attribute_type
                                         WHERE name = &apos;Téléphone&apos; LIMIT 1)
WHERE b.voided = 0
  AND (SELECT COALESCE(SUM(li.price * li.quantity), 0) FROM cashier_bill_line_item li WHERE li.bill_id = b.bill_id AND li.voided = 0) &gt; (SELECT COALESCE(SUM(bp.amount), 0) FROM cashier_bill_payment bp WHERE bp.bill_id = b.bill_id AND bp.voided = 0)
  AND NOT EXISTS (SELECT 1 FROM person_attribute dm
                  JOIN person_attribute_type dmt ON dmt.person_attribute_type_id = dm.person_attribute_type_id
                  WHERE dm.person_id = b.patient_id AND dm.voided = 0
                    AND dmt.name = &apos;demo_patient&apos; AND dm.value = &apos;true&apos;)
ORDER BY b.date_created</sqlQuery>
</org.openmrs.module.reporting.dataset.definition.SqlDataSetDefinition>', date_changed = NOW()
WHERE uuid = '0f7a0000-c1c0-4000-8000-00000000b011';

SELECT bill_line_item_id, line_item_order FROM cashier_bill_line_item WHERE bill_id = 25 ORDER BY line_item_order;
SELECT name FROM order_type WHERE uuid = '52a447d3-a64a-11e3-9aeb-50e549534c5e';
SELECT c.uuid, cn.units FROM concept_numeric cn JOIN concept c ON c.concept_id = cn.concept_id WHERE cn.concept_id IN (4182, 4184);
SELECT LOCATE('facture_uuid', serialized_data) > 0 AS dataset_ok FROM serialized_object WHERE uuid = '0f7a0000-c1c0-4000-8000-00000000b011';
