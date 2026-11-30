function P = fig_style()
P.font   = get(groot,'factoryAxesFontName');
P.fontCJK= P.font;
P.fs_title = 11; P.fs_lab = 9.5; P.fs_tick = 8.5; P.fs_leg = 8;
P.C = [ 0.22 0.35 0.55;
        0.30 0.60 0.45;
        0.85 0.58 0.28;
        0.55 0.42 0.62;
        0.75 0.30 0.30;
        0.35 0.62 0.68 ];
P.seq = interp1([0 .5 1], [0.20 0.30 0.50; 0.90 0.85 0.55; 0.75 0.25 0.20], linspace(0,1,256));
end
