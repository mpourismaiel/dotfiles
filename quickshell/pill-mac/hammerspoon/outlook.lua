-- The Outlook web address of one account, taken from its web.mail link.
return function(config,label)
    for _,account in ipairs(config.accounts or {}) do
        local link=account.label==label and account.web and account.web.mail
        local prefix=type(link)=="string" and link:lower():match("^https://[%w%.%-]+/owa/")
        if prefix then return prefix end
    end
end
