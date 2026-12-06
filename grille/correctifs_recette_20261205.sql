-- Recette du 5/12/2026 — AN-FASSE-008 : « Detail facturation par patient » sans format de sortie.
-- À appliquer après sauvegarde et accord (sh /tmp/runsql.sh < ce fichier). Idempotent.
--
-- Le rapport (1449024a…) n'a aucun « report design » : le sélecteur « Format de sortie » est vide.
-- On lui ajoute le même format Excel que « Liste des patients » (design 37).
INSERT INTO reporting_report_design (uuid, name, renderer_type, properties, creator, date_created, retired, report_definition_uuid)
SELECT 'b8f1c2d4-5e6a-4b7c-9d8e-0f1a2b3c4d58', 'Excel', 'org.openmrs.module.reporting.report.renderer.XlsReportRenderer',
       '', 1, NOW(), 0, '1449024a-4179-4beb-bad0-848c6521525c'
FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM reporting_report_design WHERE uuid = 'b8f1c2d4-5e6a-4b7c-9d8e-0f1a2b3c4d58');

-- Contrôle
SELECT id, name, renderer_type, report_definition_uuid FROM reporting_report_design
 WHERE report_definition_uuid = '1449024a-4179-4beb-bad0-848c6521525c';

-- AN-FASSE-008: expose a date range and an exact patient identifier.
-- Run after backing up OpenMRS. No clinical or billing records are changed.
START TRANSACTION;
SET @report_uuid = '1449024a-4179-4beb-bad0-848c6521525c';
SET @dataset_uuid = 'fd906ded-eb7b-4ca3-9b34-125658c1f685';

SET @parameters = CONCAT(
  '<org.openmrs.module.reporting.evaluation.parameter.Parameter id="21"><name>startDate</name><label>Date de d&#233;but</label><type>java.util.Date</type><required>true</required></org.openmrs.module.reporting.evaluation.parameter.Parameter>',
  '<org.openmrs.module.reporting.evaluation.parameter.Parameter id="22"><name>endDate</name><label>Date de fin</label><type>java.util.Date</type><required>true</required></org.openmrs.module.reporting.evaluation.parameter.Parameter>',
  '<org.openmrs.module.reporting.evaluation.parameter.Parameter id="23"><name>patientId</name><label>Identifiant patient (num&#233;ro de dossier)</label><type>java.lang.String</type><required>true</required></org.openmrs.module.reporting.evaluation.parameter.Parameter>'
);
SET @mappings = CONCAT(
  '<entry><string>startDate</string><string>${startDate}</string></entry>',
  '<entry><string>endDate</string><string>${endDate}</string></entry>',
  '<entry><string>patientId</string><string>${patientId}</string></entry>'
);
SET @old_predicate = 'DATE(b.date_created) = CURDATE()';
SET @new_predicate = CONCAT(
  'b.date_created >= DATE(:startDate)',
  ' AND DATE_ADD(DATE(:endDate), INTERVAL 1 DAY) > b.date_created',
  ' AND EXISTS (SELECT 1 FROM patient_identifier pi WHERE pi.patient_id = b.patient_id',
  ' AND pi.voided = 0 AND pi.identifier = TRIM(:patientId))'
);

-- Assert that both serialized definitions match the expected old or migrated shape.
CREATE TEMPORARY TABLE an_fasse_008_guard (valid INT NOT NULL CHECK (valid = 1));
INSERT INTO an_fasse_008_guard
SELECT COUNT(*) = 1 FROM serialized_object WHERE uuid = @dataset_uuid
  AND ((INSTR(serialized_data, '<parameters id="4"/>') AND INSTR(serialized_data, @old_predicate))
    OR (INSTR(serialized_data, @parameters) AND INSTR(serialized_data, @new_predicate)));
INSERT INTO an_fasse_008_guard
SELECT COUNT(*) = 1 FROM serialized_object WHERE uuid = @report_uuid
  AND ((INSTR(serialized_data, '<parameters id="5"/>') AND INSTR(serialized_data, '<parameterMappings id="9"/>'))
    OR (INSTR(serialized_data, @parameters) AND INSTR(serialized_data, @mappings)));

UPDATE serialized_object
SET serialized_data = REPLACE(
  REPLACE(serialized_data, '<parameters id="4"/>', CONCAT('<parameters id="4">', @parameters, '</parameters>')),
  @old_predicate, @new_predicate)
WHERE uuid = @dataset_uuid AND INSTR(serialized_data, @old_predicate);

UPDATE serialized_object
SET description = 'Actes factures pour un patient sur une periode',
    serialized_data = REPLACE(
      REPLACE(
        REPLACE(serialized_data, '<parameters id="5"/>', CONCAT('<parameters id="5">', @parameters, '</parameters>')),
        '<parameterMappings id="9"/>', CONCAT('<parameterMappings id="9">', @mappings, '</parameterMappings>')),
      '<description>Actes factures par patient - journee en cours</description>',
      '<description>Actes factures pour un patient sur une periode</description>')
WHERE uuid = @report_uuid AND INSTR(serialized_data, '<parameterMappings id="9"/>');

COMMIT;
