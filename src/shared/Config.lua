return {
    studioProfilePersistence=false, -- opt in only on a private test place; separate store
    modeId="classic", rulesVersion="phase1.1", enabledIncidentIds={},
    menuPool={"ham_cheese"}, duration=180, returnDelay=15, countdown=5,
    sizes={.40,.65,.85,1}, rooms={"easy","normal","hard"},
    levels={
        easy={low=.8,high=1.7,limit=90,cap=2,target=10},
        normal={low=.9,high=1.5,limit=60,cap=4,target=16},
        hard={low=1,high=1.25,limit=45,cap=6,target=24},
    },
}
