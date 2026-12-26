/* Satu trace per eksekusi. Jangan menjumlahkan kategori layer yang tumpang tindih. */
WITH sf AS (
  SELECT display_frame_token AS token,
         MAX(present_type = 'Late Present') AS late,
         MAX(present_type = 'Dropped Frame') AS dropped
  FROM actual_frame_timeline_slice
  WHERE surface_frame_token IS NULL AND layer_name IS NULL
    AND display_frame_token IS NOT NULL AND dur > 0
  GROUP BY display_frame_token
), layers AS (
  SELECT display_frame_token AS token,
         MAX(jank_type LIKE '%Buffer Stuffing%') AS stuffed,
         MAX(jank_type LIKE '%App Deadline Missed%') AS missed
  FROM actual_frame_timeline_slice
  WHERE layer_name IS NOT NULL AND present_type = 'Late Present'
  GROUP BY display_frame_token
), snapshots AS (
  SELECT upid, layer_name, COUNT(DISTINCT surface_frame_token) AS ids
  FROM actual_frame_timeline_slice
  WHERE layer_name LIKE '%SnapshotStartingWindow%leash%'
  GROUP BY upid, layer_name
  HAVING COUNT(DISTINCT display_frame_token) > 1
)
SELECT COUNT(*) AS sf_total, SUM(late) AS sf_late, SUM(dropped) AS sf_drop,
       COALESCE(SUM(stuffed), 0) AS layer_stuffing,
       COALESCE(SUM(missed), 0) AS layer_app_miss,
       (SELECT COUNT(*) FROM snapshots) AS snapshot_layers,
       (SELECT COUNT(*) FROM snapshots WHERE ids = 1) AS snapshot_reused
FROM sf LEFT JOIN layers USING (token);
