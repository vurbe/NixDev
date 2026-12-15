{
  good,
  host,
  verify,
  ...
}:
let
  plain = host "ILoveYou" { };
  weekly = host "aaa" { nixmass.backup.schedule = "weekly"; };
  was = good.nixosConfigurations.ILoveYou.config;
  job = c: c.services.restic.backups.home;
in
verify "option" {
  "the schedule is daily by default" = (job plain).timerConfig.OnCalendar == "daily";
  "a host can set nixmass.backup.schedule" = (job weekly).timerConfig.OnCalendar == "weekly";
  "the other backup settings are unchanged" =
    (job plain).exclude == (job was).exclude
    && (job plain).pruneOpts == (job was).pruneOpts
    && (job plain).timerConfig == (job was).timerConfig;
  "the job is still skipped until it is configured" =
    plain.systemd.services.restic-backups-home.unitConfig.ConditionPathExists
    == was.systemd.services.restic-backups-home.unitConfig.ConditionPathExists;
} ""
