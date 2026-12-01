// src/sys/arena.hats
// Tipli arena yardimcilari (E.3): dis dunyadan gelen ham int'ler `ix_try` / `nat_try` ile BIR kez
// `Ix(n)` = [k:nat | k < n] int(k) (ya da [n:nat] int(n)) tipine ayristirilir; ic erisimler dogrusal arena
// kayitlarindaki `arrayptr(a, n)` uzerinde derleme zamaninda kanitli indeksle yapilir (calisma zamani sinir kontrolu
// ve sessiz varsayilan yok).
// Ayristiricilar saf ATS'tir: airlock_int (olgu iddia etmeyen yukseltme) + `if`; C denetimi cagrilmaz.
#ifndef MINEPAINT_ARENA_HATS
#define MINEPAINT_ARENA_HATS

typedef Ix(n:int) = [k:nat | k < n] int(k)

// Ayristirma sonucu DUZ bir demettir: @(gecerli_mi, tipli_indeks). Option(...) bilincli olarak
// kullanilmaz: kutulu kurucu (Some) her cagrida bellek ayirir ve GC yoktur. Gecersiz girdide sonuc
// @(false, 0)'dir (0 her zaman aralik icinde), cagiran `gecerli_mi`yi denetlemelidir.
fn ix_try{n:pos}(i: int, n: int(n)): @(bool, Ix(n)) = let
    val k = airlock_int(i)
in
    if k >= 0 then
        (if k < n then @(true, k) else @(false, 0))
    else
        @(false, 0)
end

// Dogal sayi ayristiricisi (tahsissiz): negatif girdi @(false, 0) verir. airlock_nat'in aksine durmaz;
// dis dunyadan gelen deger icin tercih edilen yol budur.
fn nat_try(i: int): @(bool, [n:nat] int(n)) = let
    val k = airlock_int(i)
in
    if k >= 0 then @(true, k) else @(false, 0)
end

#endif
