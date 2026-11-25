/*
 * SPDX-FileCopyrightText: 2026 António Sarmento
 * SPDX-License-Identifier: Apache-2.0
 *
 * Interface of the xdplus KeyMint TA, shared with its HAL.
 */
#ifndef XDKM_TA_H
#define XDKM_TA_H

#define TA_XDKM_UUID \
	{ 0x015b5768, 0xb9dd, 0x4266, \
		{ 0xa1, 0x44, 0xb5, 0xce, 0xfc, 0xe3, 0x04, 0x50 } }

/* params[0] MEMREF_INPUT: one serialized kmr-wire request.
 * params[1] MEMREF_OUTPUT: its response; SHORT_BUFFER sets the size needed. */
#define XDKM_CMD_PROCESS	0

/* params[0] MEMREF_INPUT: the vbmeta digest (32 bytes) then the boot patch
 * level (YYYYMMDD, u32 little-endian). The boot state and key come from the
 * platform's verified-boot pseudo-TA, never from the caller. Only before the
 * first PROCESS call; later calls change nothing. */
#define XDKM_CMD_BOOT_INFO	1

/* For the gatekeeper TA only (kmgk's KM_GET_AUTHTOKEN_KEY layout):
 * params[0] MEMREF_INPUT (ignored), params[1] MEMREF_OUTPUT: the 32-byte HMAC
 * key agreed through ISharedSecret, which auth tokens are signed with. */
#define XDKM_CMD_GET_AUTHTOKEN_KEY	0x10000
#define TA_GATEKEEPER_UUID \
	{ 0x4d573443, 0x6a56, 0x4272, \
		{ 0xac, 0x6f, 0x24, 0x25, 0xaf, 0x9e, 0xf9, 0xbb } }

/* params[0] MEMREF_OUTPUT: kmr's recent warnings and errors, as text. */
#define XDKM_CMD_LOG		2

/* Largest request or response the TA accepts. */
#define XDKM_MAX_MSG		(64 * 1024)

#endif
