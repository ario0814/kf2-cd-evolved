//=============================================================================
// CD_ChatText
//=============================================================================
// Small text helpers shared by the server (CD_ChatCommander reads chat lines)
// and the client (the command bar suggests commands as you type).
//=============================================================================

class CD_ChatText extends Object
	abstract;

// Full-width letters, digits, symbols and spaces (U+FF01-FF5E, U+3000) as
// half-width: a line typed with the Japanese IME still on reads like the same
// line typed without it.  Leading spaces are dropped.
static final function string NormalizeChat(string S)
{
	local string R, Ch;
	local int i, n, c;

	n = Len(S);
	for (i = 0; i < n; i++)
	{
		Ch = Mid(S, i, 1);
		c = Asc(Ch);
		if (c >= 0xFF01 && c <= 0xFF5E)
		{
			Ch = Chr(c - 0xFEE0);
		}
		else if (c == 0x3000)
		{
			Ch = " ";
		}
		if (R == "" && Ch == " ")
		{
			continue;
		}
		R $= Ch;
	}
	return R;
}

// Edit distance (insertions, deletions, substitutions) between two short
// strings, or Limit + 1 when it is more than Limit.
static final function int Distance(string A, string B, int Limit)
{
	local array<int> Prev, Cur;
	local int i, j, LA, LB, Cost, RowMin;

	LA = Len(A);
	LB = Len(B);
	if (Abs(LA - LB) > Limit)
	{
		return Limit + 1;
	}
	Prev.Length = LB + 1;
	Cur.Length = LB + 1;
	for (j = 0; j <= LB; j++)
	{
		Prev[j] = j;
	}
	for (i = 1; i <= LA; i++)
	{
		Cur[0] = i;
		RowMin = i;
		for (j = 1; j <= LB; j++)
		{
			Cost = (Mid(A, i - 1, 1) == Mid(B, j - 1, 1)) ? 0 : 1;
			Cur[j] = Min(Min(Prev[j] + 1, Cur[j - 1] + 1), Prev[j - 1] + Cost);
			RowMin = Min(RowMin, Cur[j]);
		}
		if (RowMin > Limit)
		{
			return Limit + 1;
		}
		for (j = 0; j <= LB; j++)
		{
			Prev[j] = Cur[j];
		}
	}
	return Min(Prev[LB], Limit + 1);
}

// "%uXXXX" escapes (the generated classes keep their text ASCII) as characters.
static final function string Decode(string S)
{
	local string R, H;
	local int p, i, v, d;

	while (S != "")
	{
		p = InStr(S, "%u");
		if (p == INDEX_NONE)
		{
			return R $ S;
		}
		H = Mid(S, p + 2, 4);
		v = 0;
		for (i = 0; i < 4; i++)
		{
			d = InStr("0123456789ABCDEF", Caps(Mid(H, i, 1)));
			v = v * 16 + Max(d, 0);
		}
		R $= Left(S, p) $ Chr(v);
		S = Mid(S, p + 6);
	}
	return R;
}
