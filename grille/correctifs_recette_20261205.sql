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

-- Non fait ici (à valider) : filtre patient et période. Le jeu de données fd906ded… est figé sur
-- DATE(b.date_created) = CURDATE() et n'a aucun paramètre ; il faudrait ajouter des paramètres
-- (date de début, date de fin, identifiant patient) au jeu de données et au rapport.
