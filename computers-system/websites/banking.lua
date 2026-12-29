function onlineBanking()
    exports.bank:openBank(client, "online")
end
addEvent("computers:onlineBanking", true)
addEventHandler("computers:onlineBanking", getRootElement(), onlineBanking)
