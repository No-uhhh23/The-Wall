/* Water wearing down mountains, for tools/rim/wear.py: rock rises, every drop runs down the steepest way, streams cut
   (implicit stream power law, Braun and Willett 2013), and no side stays steeper than its rock can bear. */
#include <stdlib.h>
#include <math.h>
#include <string.h>

/* h: heights, up: rise a round, hard: steepest slope there, move: 1 where the ground may change, k: strength of the water */
void wear(float *h, const float *up, const float *hard, const unsigned char *move, float *area, int w, int rows, float sp, float k, float m, int rounds) {
	int n = w * rows;
	int *to = malloc(n * sizeof(int)), *order = malloc(n * sizeof(int)), *first = malloc(n * sizeof(int)), *next = malloc(n * sizeof(int));
	float *len = malloc(n * sizeof(float));
	int off[8] = {-1, 1, -w, w, -w - 1, -w + 1, w - 1, w + 1};
	static unsigned seed = 12345;
	for (int r = 0; r < rounds; r++) {
		for (int i = 0; i < n; i++) { first[i] = -1; area[i] = sp * sp; }
		for (int i = 0; i < n; i++) {
			to[i] = i;
			if (!move[i]) continue;
			float best = 0;
			for (int q = 0; q < 8; q++) {
				float d = q < 4 ? sp : sp * 1.41421356f, s = (h[i] - h[i + off[q]]) / d;
				seed = seed * 1664525u + 1013904223u;              /* else ridges would run in eight directions only */
				s *= .55f + .9f * (float)(seed >> 16) / 65536.f;
				if (s > best) { best = s; to[i] = i + off[q]; len[i] = d; }
			}
		}
		for (int i = 0; i < n; i++) if (to[i] != i) { next[i] = first[to[i]]; first[to[i]] = i; }
		int c = 0;
		for (int i = 0; i < n; i++) if (to[i] == i) order[c++] = i;
		for (int a = 0; a < c; a++) for (int e = first[order[a]]; e >= 0; e = next[e]) order[c++] = e;   /* downstream first */
		for (int a = n - 1; a >= 0; a--) if (to[order[a]] != order[a]) area[to[order[a]]] += area[order[a]];
		for (int a = 0; a < n; a++) {
			int i = order[a], j = to[i];
			if (!move[i]) continue;
			h[i] += up[i];
			if (j == i) continue;
			float f = k * powf(area[i], m) / len[i];
			if (h[i] > h[j]) h[i] = (h[i] + f * h[j]) / (1 + f);
			float top = h[j] + hard[i] * len[i];
			if (h[i] > top) h[i] = top;
		}
	}
	free(to); free(order); free(first); free(next); free(len);
}
