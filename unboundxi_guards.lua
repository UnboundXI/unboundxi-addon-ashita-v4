local cities = {
    southernSandoria = 230, northernSandoria = 231, bastokMines = 234, bastokMarkets = 235, portBastok = 236,
    metalworks = 237, portWindurst = 240, windurstWoods = 241,
};

local guards = {
    sandoria = {
        default = 'Arpevion, T.K. in Southern San d\'Oria (L-10)',
        [cities.southernSandoria] = 'Arpevion, T.K. (L-10) or Aravoge, T.K. (F-10)',
        [cities.northernSandoria] = 'Achantere, T.K. (C-8)',
        [cities.metalworks] = 'Glarociquet, T.K. (H-9)',
        [cities.windurstWoods] = 'Panoquieur, T.K. (G-10)',
    },
    bastok = {
        default = 'Crying Wind, I.M. in Bastok Mines (H-10)',
        [cities.bastokMines] = 'Crying Wind, I.M. (H-10)',
        [cities.bastokMarkets] = 'Rabid Wolf, I.M. (E-11)',
        [cities.portBastok] = 'Flying Axe, I.M. (L-7)',
        [cities.northernSandoria] = 'Yevgeny, I.M. (K-10)',
        [cities.portWindurst] = 'Sachetan, I.M. (E-5)',
    },
    windurst = {
        default = 'Harara, W.W. in Windurst Woods (K-10)',
        [cities.windurstWoods] = 'Harara, W.W. (K-10)',
        [cities.portWindurst] = 'Milma-Hapilma, W.W. (B-4)',
        [cities.northernSandoria] = 'Chapal-Afal, W.W. (H-9)',
        [cities.metalworks] = 'Lexun-Marixun, W.W. (I-7)',
    },
};

return function(nation, zone)
    local nationGuards = guards[nation];
    if nationGuards == nil then return 'a conquest guard of your nation'; end
    return nationGuards[zone] or nationGuards.default;
end;
