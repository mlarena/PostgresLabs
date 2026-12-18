-- Reference commands for dba2/04 HOT-обновления и самоочистка.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- HOT requires: no indexed column changes AND the new tuple fits in the page.
-- fillfactor leaves free space so the new version can stay on the page.
-- Otherwise t_ctid points to another page and the index gains a second entry.
-- Bits: heap hot updated (t_infomask2 & 16384), heap only tuple (& 32768).
