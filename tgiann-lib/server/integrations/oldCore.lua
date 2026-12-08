-- tgiann-lib replaces tgiann-core (v4). A tgiann-core left on the server keeps its own tables and data next to the
-- lib's, so its presence is an error until the folder is deleted.
if GetResourceState("tgiann-core") ~= "missing" then
    tgiLib.SpamError("^1tgiann-core is still on this server. tgiann-lib replaces it: update all your TGIANN scripts, then delete the tgiann-core folder and remove it from server.cfg^0")
end
