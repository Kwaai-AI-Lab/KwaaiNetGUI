// This is a generated file - do not edit.
//
// Generated from kwaai.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports
// ignore_for_file: unused_import

import 'dart:convert' as $convert;
import 'dart:core' as $core;
import 'dart:typed_data' as $typed_data;

@$core.Deprecated('Use updateReasonDescriptor instead')
const UpdateReason$json = {
  '1': 'UpdateReason',
  '2': [
    {'1': 'UPDATE_REASON_TICK', '2': 0},
    {'1': 'UPDATE_REASON_REACHABILITY', '2': 1},
    {'1': 'UPDATE_REASON_PEERS', '2': 2},
    {'1': 'UPDATE_REASON_HEARTBEAT', '2': 3},
  ],
};

/// Descriptor for `UpdateReason`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List updateReasonDescriptor = $convert.base64Decode(
    'CgxVcGRhdGVSZWFzb24SFgoSVVBEQVRFX1JFQVNPTl9USUNLEAASHgoaVVBEQVRFX1JFQVNPTl'
    '9SRUFDSEFCSUxJVFkQARIXChNVUERBVEVfUkVBU09OX1BFRVJTEAISGwoXVVBEQVRFX1JFQVNP'
    'Tl9IRUFSVEJFQVQQAw==');

@$core.Deprecated('Use peerConnKindDescriptor instead')
const PeerConnKind$json = {
  '1': 'PeerConnKind',
  '2': [
    {'1': 'PEER_CONN_KIND_DIRECT', '2': 0},
    {'1': 'PEER_CONN_KIND_RELAY', '2': 1},
  ],
};

/// Descriptor for `PeerConnKind`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List peerConnKindDescriptor = $convert.base64Decode(
    'CgxQZWVyQ29ubktpbmQSGQoVUEVFUl9DT05OX0tJTkRfRElSRUNUEAASGAoUUEVFUl9DT05OX0'
    'tJTkRfUkVMQVkQAQ==');

@$core.Deprecated('Use dhtRoleDescriptor instead')
const DhtRole$json = {
  '1': 'DhtRole',
  '2': [
    {'1': 'DHT_ROLE_UNKNOWN', '2': 0},
    {'1': 'DHT_ROLE_SERVER', '2': 1},
    {'1': 'DHT_ROLE_CLIENT', '2': 2},
  ],
};

/// Descriptor for `DhtRole`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List dhtRoleDescriptor = $convert.base64Decode(
    'CgdEaHRSb2xlEhQKEERIVF9ST0xFX1VOS05PV04QABITCg9ESFRfUk9MRV9TRVJWRVIQARITCg'
    '9ESFRfUk9MRV9DTElFTlQQAg==');

@$core.Deprecated('Use kadStatusDescriptor instead')
const KadStatus$json = {
  '1': 'KadStatus',
  '2': [
    {'1': 'KAD_STATUS_UNSPECIFIED', '2': 0},
    {'1': 'KAD_STATUS_CONNECTED', '2': 1},
    {'1': 'KAD_STATUS_DISCONNECTED', '2': 2},
  ],
};

/// Descriptor for `KadStatus`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List kadStatusDescriptor = $convert.base64Decode(
    'CglLYWRTdGF0dXMSGgoWS0FEX1NUQVRVU19VTlNQRUNJRklFRBAAEhgKFEtBRF9TVEFUVVNfQ0'
    '9OTkVDVEVEEAESGwoXS0FEX1NUQVRVU19ESVNDT05ORUNURUQQAg==');

@$core.Deprecated('Use storageReachabilityDescriptor instead')
const StorageReachability$json = {
  '1': 'StorageReachability',
  '2': [
    {'1': 'STORAGE_REACHABILITY_UNKNOWN', '2': 0},
    {'1': 'STORAGE_REACHABILITY_REACHABLE', '2': 1},
    {'1': 'STORAGE_REACHABILITY_UNREACHABLE', '2': 2},
  ],
};

/// Descriptor for `StorageReachability`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List storageReachabilityDescriptor = $convert.base64Decode(
    'ChNTdG9yYWdlUmVhY2hhYmlsaXR5EiAKHFNUT1JBR0VfUkVBQ0hBQklMSVRZX1VOS05PV04QAB'
    'IiCh5TVE9SQUdFX1JFQUNIQUJJTElUWV9SRUFDSEFCTEUQARIkCiBTVE9SQUdFX1JFQUNIQUJJ'
    'TElUWV9VTlJFQUNIQUJMRRAC');

@$core.Deprecated('Use inferencePhaseDescriptor instead')
const InferencePhase$json = {
  '1': 'InferencePhase',
  '2': [
    {'1': 'INFERENCE_PHASE_UNSPECIFIED', '2': 0},
    {'1': 'INFERENCE_PHASE_RESOLVED', '2': 1},
    {'1': 'INFERENCE_PHASE_DISCOVERY_START', '2': 2},
    {'1': 'INFERENCE_PHASE_DISCOVERY_RESULT', '2': 3},
    {'1': 'INFERENCE_PHASE_CIRCUIT_LOADED', '2': 4},
    {'1': 'INFERENCE_PHASE_CHAIN_PINNED', '2': 5},
    {'1': 'INFERENCE_PHASE_PEER_DIAL_START', '2': 13},
    {'1': 'INFERENCE_PHASE_PEER_DIAL', '2': 6},
    {'1': 'INFERENCE_PHASE_HOP_START', '2': 7},
    {'1': 'INFERENCE_PHASE_HOP_OK', '2': 8},
    {'1': 'INFERENCE_PHASE_HOP_FAILED', '2': 9},
    {'1': 'INFERENCE_PHASE_PATH_REBUILD', '2': 10},
    {'1': 'INFERENCE_PHASE_TOKEN_SAMPLED', '2': 11},
    {'1': 'INFERENCE_PHASE_COMPLETE', '2': 12},
  ],
};

/// Descriptor for `InferencePhase`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List inferencePhaseDescriptor = $convert.base64Decode(
    'Cg5JbmZlcmVuY2VQaGFzZRIfChtJTkZFUkVOQ0VfUEhBU0VfVU5TUEVDSUZJRUQQABIcChhJTk'
    'ZFUkVOQ0VfUEhBU0VfUkVTT0xWRUQQARIjCh9JTkZFUkVOQ0VfUEhBU0VfRElTQ09WRVJZX1NU'
    'QVJUEAISJAogSU5GRVJFTkNFX1BIQVNFX0RJU0NPVkVSWV9SRVNVTFQQAxIiCh5JTkZFUkVOQ0'
    'VfUEhBU0VfQ0lSQ1VJVF9MT0FERUQQBBIgChxJTkZFUkVOQ0VfUEhBU0VfQ0hBSU5fUElOTkVE'
    'EAUSIwofSU5GRVJFTkNFX1BIQVNFX1BFRVJfRElBTF9TVEFSVBANEh0KGUlORkVSRU5DRV9QSE'
    'FTRV9QRUVSX0RJQUwQBhIdChlJTkZFUkVOQ0VfUEhBU0VfSE9QX1NUQVJUEAcSGgoWSU5GRVJF'
    'TkNFX1BIQVNFX0hPUF9PSxAIEh4KGklORkVSRU5DRV9QSEFTRV9IT1BfRkFJTEVEEAkSIAocSU'
    '5GRVJFTkNFX1BIQVNFX1BBVEhfUkVCVUlMRBAKEiEKHUlORkVSRU5DRV9QSEFTRV9UT0tFTl9T'
    'QU1QTEVEEAsSHAoYSU5GRVJFTkNFX1BIQVNFX0NPTVBMRVRFEAw=');

@$core.Deprecated('Use hopFailureDescriptor instead')
const HopFailure$json = {
  '1': 'HopFailure',
  '2': [
    {'1': 'HOP_FAILURE_UNSPECIFIED', '2': 0},
    {'1': 'HOP_FAILURE_NO_HANDLER', '2': 1},
    {'1': 'HOP_FAILURE_TRANSIENT', '2': 2},
    {'1': 'HOP_FAILURE_TIMEOUT', '2': 3},
    {'1': 'HOP_FAILURE_OTHER', '2': 4},
    {'1': 'HOP_FAILURE_KV_STALE', '2': 5},
  ],
};

/// Descriptor for `HopFailure`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List hopFailureDescriptor = $convert.base64Decode(
    'CgpIb3BGYWlsdXJlEhsKF0hPUF9GQUlMVVJFX1VOU1BFQ0lGSUVEEAASGgoWSE9QX0ZBSUxVUk'
    'VfTk9fSEFORExFUhABEhkKFUhPUF9GQUlMVVJFX1RSQU5TSUVOVBACEhcKE0hPUF9GQUlMVVJF'
    'X1RJTUVPVVQQAxIVChFIT1BfRkFJTFVSRV9PVEhFUhAEEhgKFEhPUF9GQUlMVVJFX0tWX1NUQU'
    'xFEAU=');

@$core.Deprecated('Use dhtRecordKindDescriptor instead')
const DhtRecordKind$json = {
  '1': 'DhtRecordKind',
  '2': [
    {'1': 'DHT_RECORD_KIND_UNSPECIFIED', '2': 0},
    {'1': 'DHT_RECORD_KIND_REGULAR', '2': 1},
    {'1': 'DHT_RECORD_KIND_DICTIONARY', '2': 2},
  ],
};

/// Descriptor for `DhtRecordKind`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List dhtRecordKindDescriptor = $convert.base64Decode(
    'Cg1EaHRSZWNvcmRLaW5kEh8KG0RIVF9SRUNPUkRfS0lORF9VTlNQRUNJRklFRBAAEhsKF0RIVF'
    '9SRUNPUkRfS0lORF9SRUdVTEFSEAESHgoaREhUX1JFQ09SRF9LSU5EX0RJQ1RJT05BUlkQAg==');

@$core.Deprecated('Use mediaKindDescriptor instead')
const MediaKind$json = {
  '1': 'MediaKind',
  '2': [
    {'1': 'MEDIA_KIND_UNSPECIFIED', '2': 0},
    {'1': 'MEDIA_KIND_AUDIO', '2': 1},
    {'1': 'MEDIA_KIND_VIDEO', '2': 2},
  ],
};

/// Descriptor for `MediaKind`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List mediaKindDescriptor = $convert.base64Decode(
    'CglNZWRpYUtpbmQSGgoWTUVESUFfS0lORF9VTlNQRUNJRklFRBAAEhQKEE1FRElBX0tJTkRfQV'
    'VESU8QARIUChBNRURJQV9LSU5EX1ZJREVPEAI=');

@$core.Deprecated('Use mediaFormatDescriptor instead')
const MediaFormat$json = {
  '1': 'MediaFormat',
  '2': [
    {'1': 'MEDIA_FORMAT_UNSPECIFIED', '2': 0},
    {'1': 'MEDIA_FORMAT_PCM_S16LE', '2': 1},
  ],
};

/// Descriptor for `MediaFormat`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List mediaFormatDescriptor = $convert.base64Decode(
    'CgtNZWRpYUZvcm1hdBIcChhNRURJQV9GT1JNQVRfVU5TUEVDSUZJRUQQABIaChZNRURJQV9GT1'
    'JNQVRfUENNX1MxNkxFEAE=');

@$core.Deprecated('Use mediaEventKindDescriptor instead')
const MediaEventKind$json = {
  '1': 'MediaEventKind',
  '2': [
    {'1': 'MEDIA_EVENT_UNSPECIFIED', '2': 0},
    {'1': 'SPEECH_START', '2': 1},
    {'1': 'PARTIAL', '2': 2},
    {'1': 'SPEECH_END', '2': 3},
    {'1': 'FINAL', '2': 4},
    {'1': 'SEGMENT_START', '2': 5},
    {'1': 'MODEL_PROGRESS', '2': 6},
  ],
};

/// Descriptor for `MediaEventKind`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List mediaEventKindDescriptor = $convert.base64Decode(
    'Cg5NZWRpYUV2ZW50S2luZBIbChdNRURJQV9FVkVOVF9VTlNQRUNJRklFRBAAEhAKDFNQRUVDSF'
    '9TVEFSVBABEgsKB1BBUlRJQUwQAhIOCgpTUEVFQ0hfRU5EEAMSCQoFRklOQUwQBBIRCg1TRUdN'
    'RU5UX1NUQVJUEAUSEgoOTU9ERUxfUFJPR1JFU1MQBg==');

@$core.Deprecated('Use clientFrameDescriptor instead')
const ClientFrame$json = {
  '1': 'ClientFrame',
  '2': [
    {'1': 'id', '3': 1, '4': 1, '5': 4, '10': 'id'},
    {
      '1': 'ping',
      '3': 10,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.PingRequest',
      '9': 0,
      '10': 'ping'
    },
    {
      '1': 'generate',
      '3': 11,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.GenerateRequest',
      '9': 0,
      '10': 'generate'
    },
    {
      '1': 'shard_run',
      '3': 12,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.ShardRunRequest',
      '9': 0,
      '10': 'shardRun'
    },
    {
      '1': 'status',
      '3': 13,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.StatusRequest',
      '9': 0,
      '10': 'status'
    },
    {
      '1': 'cancel',
      '3': 14,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.Cancel',
      '9': 0,
      '10': 'cancel'
    },
    {
      '1': 'rag_status',
      '3': 20,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.RagStatusRequest',
      '9': 0,
      '10': 'ragStatus'
    },
    {
      '1': 'rag_init',
      '3': 21,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.RagInitRequest',
      '9': 0,
      '10': 'ragInit'
    },
    {
      '1': 'rag_ingest',
      '3': 22,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.RagIngestRequest',
      '9': 0,
      '10': 'ragIngest'
    },
    {
      '1': 'rag_ingest_data',
      '3': 24,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.RagIngestData',
      '9': 0,
      '10': 'ragIngestData'
    },
    {
      '1': 'rag_query',
      '3': 23,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.RagQueryRequest',
      '9': 0,
      '10': 'ragQuery'
    },
    {
      '1': 'block_coverage',
      '3': 15,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.BlockCoverageRequest',
      '9': 0,
      '10': 'blockCoverage'
    },
    {
      '1': 'network',
      '3': 17,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.NetworkRequest',
      '9': 0,
      '10': 'network'
    },
    {
      '1': 'connect',
      '3': 18,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.ConnectRequest',
      '9': 0,
      '10': 'connect'
    },
    {
      '1': 'storage_discovery',
      '3': 16,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.StorageDiscoveryRequest',
      '9': 0,
      '10': 'storageDiscovery'
    },
    {
      '1': 'rag_delete',
      '3': 25,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.RagDeleteRequest',
      '9': 0,
      '10': 'ragDelete'
    },
    {
      '1': 'dht_records',
      '3': 26,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.DhtRecordsRequest',
      '9': 0,
      '10': 'dhtRecords'
    },
    {
      '1': 'media_open',
      '3': 30,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaOpen',
      '9': 0,
      '10': 'mediaOpen'
    },
    {
      '1': 'media_chunk',
      '3': 31,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaChunk',
      '9': 0,
      '10': 'mediaChunk'
    },
    {
      '1': 'media_text',
      '3': 32,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaText',
      '9': 0,
      '10': 'mediaText'
    },
    {
      '1': 'media_status',
      '3': 33,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaStatusRequest',
      '9': 0,
      '10': 'mediaStatus'
    },
    {
      '1': 'downloads',
      '3': 34,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.DownloadsRequest',
      '9': 0,
      '10': 'downloads'
    },
  ],
  '8': [
    {'1': 'body'},
  ],
};

/// Descriptor for `ClientFrame`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List clientFrameDescriptor = $convert.base64Decode(
    'CgtDbGllbnRGcmFtZRIOCgJpZBgBIAEoBFICaWQSKwoEcGluZxgKIAEoCzIVLmt3YWFpLnYxLl'
    'BpbmdSZXF1ZXN0SABSBHBpbmcSNwoIZ2VuZXJhdGUYCyABKAsyGS5rd2FhaS52MS5HZW5lcmF0'
    'ZVJlcXVlc3RIAFIIZ2VuZXJhdGUSOAoJc2hhcmRfcnVuGAwgASgLMhkua3dhYWkudjEuU2hhcm'
    'RSdW5SZXF1ZXN0SABSCHNoYXJkUnVuEjEKBnN0YXR1cxgNIAEoCzIXLmt3YWFpLnYxLlN0YXR1'
    'c1JlcXVlc3RIAFIGc3RhdHVzEioKBmNhbmNlbBgOIAEoCzIQLmt3YWFpLnYxLkNhbmNlbEgAUg'
    'ZjYW5jZWwSOwoKcmFnX3N0YXR1cxgUIAEoCzIaLmt3YWFpLnYxLlJhZ1N0YXR1c1JlcXVlc3RI'
    'AFIJcmFnU3RhdHVzEjUKCHJhZ19pbml0GBUgASgLMhgua3dhYWkudjEuUmFnSW5pdFJlcXVlc3'
    'RIAFIHcmFnSW5pdBI7CgpyYWdfaW5nZXN0GBYgASgLMhoua3dhYWkudjEuUmFnSW5nZXN0UmVx'
    'dWVzdEgAUglyYWdJbmdlc3QSQQoPcmFnX2luZ2VzdF9kYXRhGBggASgLMhcua3dhYWkudjEuUm'
    'FnSW5nZXN0RGF0YUgAUg1yYWdJbmdlc3REYXRhEjgKCXJhZ19xdWVyeRgXIAEoCzIZLmt3YWFp'
    'LnYxLlJhZ1F1ZXJ5UmVxdWVzdEgAUghyYWdRdWVyeRJHCg5ibG9ja19jb3ZlcmFnZRgPIAEoCz'
    'IeLmt3YWFpLnYxLkJsb2NrQ292ZXJhZ2VSZXF1ZXN0SABSDWJsb2NrQ292ZXJhZ2USNAoHbmV0'
    'd29yaxgRIAEoCzIYLmt3YWFpLnYxLk5ldHdvcmtSZXF1ZXN0SABSB25ldHdvcmsSNAoHY29ubm'
    'VjdBgSIAEoCzIYLmt3YWFpLnYxLkNvbm5lY3RSZXF1ZXN0SABSB2Nvbm5lY3QSUAoRc3RvcmFn'
    'ZV9kaXNjb3ZlcnkYECABKAsyIS5rd2FhaS52MS5TdG9yYWdlRGlzY292ZXJ5UmVxdWVzdEgAUh'
    'BzdG9yYWdlRGlzY292ZXJ5EjsKCnJhZ19kZWxldGUYGSABKAsyGi5rd2FhaS52MS5SYWdEZWxl'
    'dGVSZXF1ZXN0SABSCXJhZ0RlbGV0ZRI+CgtkaHRfcmVjb3JkcxgaIAEoCzIbLmt3YWFpLnYxLk'
    'RodFJlY29yZHNSZXF1ZXN0SABSCmRodFJlY29yZHMSNAoKbWVkaWFfb3BlbhgeIAEoCzITLmt3'
    'YWFpLnYxLk1lZGlhT3BlbkgAUgltZWRpYU9wZW4SNwoLbWVkaWFfY2h1bmsYHyABKAsyFC5rd2'
    'FhaS52MS5NZWRpYUNodW5rSABSCm1lZGlhQ2h1bmsSNAoKbWVkaWFfdGV4dBggIAEoCzITLmt3'
    'YWFpLnYxLk1lZGlhVGV4dEgAUgltZWRpYVRleHQSQQoMbWVkaWFfc3RhdHVzGCEgASgLMhwua3'
    'dhYWkudjEuTWVkaWFTdGF0dXNSZXF1ZXN0SABSC21lZGlhU3RhdHVzEjoKCWRvd25sb2Fkcxgi'
    'IAEoCzIaLmt3YWFpLnYxLkRvd25sb2Fkc1JlcXVlc3RIAFIJZG93bmxvYWRzQgYKBGJvZHk=');

@$core.Deprecated('Use serverFrameDescriptor instead')
const ServerFrame$json = {
  '1': 'ServerFrame',
  '2': [
    {'1': 'id', '3': 1, '4': 1, '5': 4, '10': 'id'},
    {
      '1': 'pong',
      '3': 10,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.PingReply',
      '9': 0,
      '10': 'pong'
    },
    {
      '1': 'token',
      '3': 11,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.ChatToken',
      '9': 0,
      '10': 'token'
    },
    {
      '1': 'done',
      '3': 12,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.Done',
      '9': 0,
      '10': 'done'
    },
    {
      '1': 'error',
      '3': 13,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.Error',
      '9': 0,
      '10': 'error'
    },
    {
      '1': 'status',
      '3': 14,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.StatusReply',
      '9': 0,
      '10': 'status'
    },
    {
      '1': 'rag_status',
      '3': 20,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.RagStatusUpdate',
      '9': 0,
      '10': 'ragStatus'
    },
    {
      '1': 'rag_init',
      '3': 21,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.RagInitReply',
      '9': 0,
      '10': 'ragInit'
    },
    {
      '1': 'rag_progress',
      '3': 22,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.RagProgress',
      '9': 0,
      '10': 'ragProgress'
    },
    {
      '1': 'rag_query',
      '3': 23,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.RagQueryReply',
      '9': 0,
      '10': 'ragQuery'
    },
    {
      '1': 'rag_ingest',
      '3': 24,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.RagIngestReply',
      '9': 0,
      '10': 'ragIngest'
    },
    {
      '1': 'block_coverage',
      '3': 15,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.BlockCoverageUpdate',
      '9': 0,
      '10': 'blockCoverage'
    },
    {
      '1': 'network',
      '3': 17,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.NetworkUpdate',
      '9': 0,
      '10': 'network'
    },
    {
      '1': 'connect',
      '3': 18,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.ConnectReply',
      '9': 0,
      '10': 'connect'
    },
    {
      '1': 'storage',
      '3': 16,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.StorageUpdate',
      '9': 0,
      '10': 'storage'
    },
    {
      '1': 'inference_event',
      '3': 19,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.InferenceEvent',
      '9': 0,
      '10': 'inferenceEvent'
    },
    {
      '1': 'rag_delete',
      '3': 25,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.RagDeleteReply',
      '9': 0,
      '10': 'ragDelete'
    },
    {
      '1': 'dht_records',
      '3': 26,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.DhtRecordsReply',
      '9': 0,
      '10': 'dhtRecords'
    },
    {
      '1': 'conversation_cache',
      '3': 29,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.ConversationCache',
      '9': 0,
      '10': 'conversationCache'
    },
    {
      '1': 'media_event',
      '3': 30,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaEvent',
      '9': 0,
      '10': 'mediaEvent'
    },
    {
      '1': 'media_chunk',
      '3': 31,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaChunk',
      '9': 0,
      '10': 'mediaChunk'
    },
    {
      '1': 'media_status',
      '3': 32,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaStatus',
      '9': 0,
      '10': 'mediaStatus'
    },
    {
      '1': 'downloads',
      '3': 33,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.DownloadsUpdate',
      '9': 0,
      '10': 'downloads'
    },
  ],
  '8': [
    {'1': 'body'},
  ],
};

/// Descriptor for `ServerFrame`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List serverFrameDescriptor = $convert.base64Decode(
    'CgtTZXJ2ZXJGcmFtZRIOCgJpZBgBIAEoBFICaWQSKQoEcG9uZxgKIAEoCzITLmt3YWFpLnYxLl'
    'BpbmdSZXBseUgAUgRwb25nEisKBXRva2VuGAsgASgLMhMua3dhYWkudjEuQ2hhdFRva2VuSABS'
    'BXRva2VuEiQKBGRvbmUYDCABKAsyDi5rd2FhaS52MS5Eb25lSABSBGRvbmUSJwoFZXJyb3IYDS'
    'ABKAsyDy5rd2FhaS52MS5FcnJvckgAUgVlcnJvchIvCgZzdGF0dXMYDiABKAsyFS5rd2FhaS52'
    'MS5TdGF0dXNSZXBseUgAUgZzdGF0dXMSOgoKcmFnX3N0YXR1cxgUIAEoCzIZLmt3YWFpLnYxLl'
    'JhZ1N0YXR1c1VwZGF0ZUgAUglyYWdTdGF0dXMSMwoIcmFnX2luaXQYFSABKAsyFi5rd2FhaS52'
    'MS5SYWdJbml0UmVwbHlIAFIHcmFnSW5pdBI6CgxyYWdfcHJvZ3Jlc3MYFiABKAsyFS5rd2FhaS'
    '52MS5SYWdQcm9ncmVzc0gAUgtyYWdQcm9ncmVzcxI2CglyYWdfcXVlcnkYFyABKAsyFy5rd2Fh'
    'aS52MS5SYWdRdWVyeVJlcGx5SABSCHJhZ1F1ZXJ5EjkKCnJhZ19pbmdlc3QYGCABKAsyGC5rd2'
    'FhaS52MS5SYWdJbmdlc3RSZXBseUgAUglyYWdJbmdlc3QSRgoOYmxvY2tfY292ZXJhZ2UYDyAB'
    'KAsyHS5rd2FhaS52MS5CbG9ja0NvdmVyYWdlVXBkYXRlSABSDWJsb2NrQ292ZXJhZ2USMwoHbm'
    'V0d29yaxgRIAEoCzIXLmt3YWFpLnYxLk5ldHdvcmtVcGRhdGVIAFIHbmV0d29yaxIyCgdjb25u'
    'ZWN0GBIgASgLMhYua3dhYWkudjEuQ29ubmVjdFJlcGx5SABSB2Nvbm5lY3QSMwoHc3RvcmFnZR'
    'gQIAEoCzIXLmt3YWFpLnYxLlN0b3JhZ2VVcGRhdGVIAFIHc3RvcmFnZRJDCg9pbmZlcmVuY2Vf'
    'ZXZlbnQYEyABKAsyGC5rd2FhaS52MS5JbmZlcmVuY2VFdmVudEgAUg5pbmZlcmVuY2VFdmVudB'
    'I5CgpyYWdfZGVsZXRlGBkgASgLMhgua3dhYWkudjEuUmFnRGVsZXRlUmVwbHlIAFIJcmFnRGVs'
    'ZXRlEjwKC2RodF9yZWNvcmRzGBogASgLMhkua3dhYWkudjEuRGh0UmVjb3Jkc1JlcGx5SABSCm'
    'RodFJlY29yZHMSTAoSY29udmVyc2F0aW9uX2NhY2hlGB0gASgLMhsua3dhYWkudjEuQ29udmVy'
    'c2F0aW9uQ2FjaGVIAFIRY29udmVyc2F0aW9uQ2FjaGUSNwoLbWVkaWFfZXZlbnQYHiABKAsyFC'
    '5rd2FhaS52MS5NZWRpYUV2ZW50SABSCm1lZGlhRXZlbnQSNwoLbWVkaWFfY2h1bmsYHyABKAsy'
    'FC5rd2FhaS52MS5NZWRpYUNodW5rSABSCm1lZGlhQ2h1bmsSOgoMbWVkaWFfc3RhdHVzGCAgAS'
    'gLMhUua3dhYWkudjEuTWVkaWFTdGF0dXNIAFILbWVkaWFTdGF0dXMSOQoJZG93bmxvYWRzGCEg'
    'ASgLMhkua3dhYWkudjEuRG93bmxvYWRzVXBkYXRlSABSCWRvd25sb2Fkc0IGCgRib2R5');

@$core.Deprecated('Use conversationCacheDescriptor instead')
const ConversationCache$json = {
  '1': 'ConversationCache',
  '2': [
    {'1': 'conversation_id', '3': 1, '4': 1, '5': 9, '10': 'conversationId'},
    {
      '1': 'state',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.ConversationCache.State',
      '10': 'state'
    },
    {'1': 'cached_tokens', '3': 3, '4': 1, '5': 13, '10': 'cachedTokens'},
    {'1': 'reused_tokens', '3': 4, '4': 1, '5': 13, '10': 'reusedTokens'},
    {'1': 'prefill_tokens', '3': 5, '4': 1, '5': 13, '10': 'prefillTokens'},
    {
      '1': 'expires_at_unix_ms',
      '3': 6,
      '4': 1,
      '5': 3,
      '9': 0,
      '10': 'expiresAtUnixMs',
      '17': true
    },
    {
      '1': 'miss_reason',
      '3': 7,
      '4': 1,
      '5': 9,
      '9': 1,
      '10': 'missReason',
      '17': true
    },
  ],
  '4': [ConversationCache_State$json],
  '8': [
    {'1': '_expires_at_unix_ms'},
    {'1': '_miss_reason'},
  ],
};

@$core.Deprecated('Use conversationCacheDescriptor instead')
const ConversationCache_State$json = {
  '1': 'State',
  '2': [
    {'1': 'NONE', '2': 0},
    {'1': 'HIT', '2': 1},
    {'1': 'PARTIAL', '2': 2},
    {'1': 'MISS', '2': 3},
    {'1': 'EXPIRED', '2': 4},
  ],
};

/// Descriptor for `ConversationCache`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List conversationCacheDescriptor = $convert.base64Decode(
    'ChFDb252ZXJzYXRpb25DYWNoZRInCg9jb252ZXJzYXRpb25faWQYASABKAlSDmNvbnZlcnNhdG'
    'lvbklkEjcKBXN0YXRlGAIgASgOMiEua3dhYWkudjEuQ29udmVyc2F0aW9uQ2FjaGUuU3RhdGVS'
    'BXN0YXRlEiMKDWNhY2hlZF90b2tlbnMYAyABKA1SDGNhY2hlZFRva2VucxIjCg1yZXVzZWRfdG'
    '9rZW5zGAQgASgNUgxyZXVzZWRUb2tlbnMSJQoOcHJlZmlsbF90b2tlbnMYBSABKA1SDXByZWZp'
    'bGxUb2tlbnMSMAoSZXhwaXJlc19hdF91bml4X21zGAYgASgDSABSD2V4cGlyZXNBdFVuaXhNc4'
    'gBARIkCgttaXNzX3JlYXNvbhgHIAEoCUgBUgptaXNzUmVhc29uiAEBIj4KBVN0YXRlEggKBE5P'
    'TkUQABIHCgNISVQQARILCgdQQVJUSUFMEAISCAoETUlTUxADEgsKB0VYUElSRUQQBEIVChNfZX'
    'hwaXJlc19hdF91bml4X21zQg4KDF9taXNzX3JlYXNvbg==');

@$core.Deprecated('Use cancelDescriptor instead')
const Cancel$json = {
  '1': 'Cancel',
  '2': [
    {'1': 'target_id', '3': 1, '4': 1, '5': 4, '10': 'targetId'},
  ],
};

/// Descriptor for `Cancel`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List cancelDescriptor = $convert
    .base64Decode('CgZDYW5jZWwSGwoJdGFyZ2V0X2lkGAEgASgEUgh0YXJnZXRJZA==');

@$core.Deprecated('Use doneDescriptor instead')
const Done$json = {
  '1': 'Done',
};

/// Descriptor for `Done`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List doneDescriptor = $convert.base64Decode('CgREb25l');

@$core.Deprecated('Use errorDescriptor instead')
const Error$json = {
  '1': 'Error',
  '2': [
    {
      '1': 'code',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.Error.Code',
      '10': 'code'
    },
    {'1': 'message', '3': 2, '4': 1, '5': 9, '10': 'message'},
  ],
  '4': [Error_Code$json],
};

@$core.Deprecated('Use errorDescriptor instead')
const Error_Code$json = {
  '1': 'Code',
  '2': [
    {'1': 'UNKNOWN', '2': 0},
    {'1': 'INVALID_ARGUMENT', '2': 1},
    {'1': 'NOT_FOUND', '2': 2},
    {'1': 'UNAVAILABLE', '2': 3},
    {'1': 'CANCELLED', '2': 4},
    {'1': 'INTERNAL', '2': 5},
    {'1': 'UNIMPLEMENTED', '2': 6},
    {'1': 'NO_PEERS_FOR_MODEL', '2': 7},
    {'1': 'INSUFFICIENT_COVERAGE', '2': 8},
    {'1': 'ALL_CANDIDATES_FAILED', '2': 9},
    {'1': 'MODEL_LOAD_FAILED', '2': 10},
  ],
};

/// Descriptor for `Error`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List errorDescriptor = $convert.base64Decode(
    'CgVFcnJvchIoCgRjb2RlGAEgASgOMhQua3dhYWkudjEuRXJyb3IuQ29kZVIEY29kZRIYCgdtZX'
    'NzYWdlGAIgASgJUgdtZXNzYWdlIt4BCgRDb2RlEgsKB1VOS05PV04QABIUChBJTlZBTElEX0FS'
    'R1VNRU5UEAESDQoJTk9UX0ZPVU5EEAISDwoLVU5BVkFJTEFCTEUQAxINCglDQU5DRUxMRUQQBB'
    'IMCghJTlRFUk5BTBAFEhEKDVVOSU1QTEVNRU5URUQQBhIWChJOT19QRUVSU19GT1JfTU9ERUwQ'
    'BxIZChVJTlNVRkZJQ0lFTlRfQ09WRVJBR0UQCBIZChVBTExfQ0FORElEQVRFU19GQUlMRUQQCR'
    'IVChFNT0RFTF9MT0FEX0ZBSUxFRBAK');

@$core.Deprecated('Use pingRequestDescriptor instead')
const PingRequest$json = {
  '1': 'PingRequest',
};

/// Descriptor for `PingRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List pingRequestDescriptor =
    $convert.base64Decode('CgtQaW5nUmVxdWVzdA==');

@$core.Deprecated('Use pingReplyDescriptor instead')
const PingReply$json = {
  '1': 'PingReply',
  '2': [
    {'1': 'server_time', '3': 1, '4': 1, '5': 9, '10': 'serverTime'},
  ],
};

/// Descriptor for `PingReply`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List pingReplyDescriptor = $convert.base64Decode(
    'CglQaW5nUmVwbHkSHwoLc2VydmVyX3RpbWUYASABKAlSCnNlcnZlclRpbWU=');

@$core.Deprecated('Use generateRequestDescriptor instead')
const GenerateRequest$json = {
  '1': 'GenerateRequest',
  '2': [
    {'1': 'role', '3': 1, '4': 1, '5': 9, '10': 'role'},
    {'1': 'content', '3': 2, '4': 1, '5': 9, '10': 'content'},
    {
      '1': 'conversation_id',
      '3': 3,
      '4': 1,
      '5': 9,
      '9': 0,
      '10': 'conversationId',
      '17': true
    },
  ],
  '8': [
    {'1': '_conversation_id'},
  ],
};

/// Descriptor for `GenerateRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List generateRequestDescriptor = $convert.base64Decode(
    'Cg9HZW5lcmF0ZVJlcXVlc3QSEgoEcm9sZRgBIAEoCVIEcm9sZRIYCgdjb250ZW50GAIgASgJUg'
    'djb250ZW50EiwKD2NvbnZlcnNhdGlvbl9pZBgDIAEoCUgAUg5jb252ZXJzYXRpb25JZIgBAUIS'
    'ChBfY29udmVyc2F0aW9uX2lk');

@$core.Deprecated('Use shardRunRequestDescriptor instead')
const ShardRunRequest$json = {
  '1': 'ShardRunRequest',
  '2': [
    {'1': 'role', '3': 1, '4': 1, '5': 9, '10': 'role'},
    {'1': 'content', '3': 2, '4': 1, '5': 9, '10': 'content'},
    {'1': 'model', '3': 3, '4': 1, '5': 9, '9': 0, '10': 'model', '17': true},
    {
      '1': 'conversation_id',
      '3': 4,
      '4': 1,
      '5': 9,
      '9': 1,
      '10': 'conversationId',
      '17': true
    },
    {'1': 'events', '3': 5, '4': 1, '5': 8, '10': 'events'},
    {
      '1': 'messages',
      '3': 6,
      '4': 3,
      '5': 11,
      '6': '.kwaai.v1.ChatTurn',
      '10': 'messages'
    },
    {'1': 'continue_final', '3': 7, '4': 1, '5': 8, '10': 'continueFinal'},
  ],
  '8': [
    {'1': '_model'},
    {'1': '_conversation_id'},
  ],
};

/// Descriptor for `ShardRunRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List shardRunRequestDescriptor = $convert.base64Decode(
    'Cg9TaGFyZFJ1blJlcXVlc3QSEgoEcm9sZRgBIAEoCVIEcm9sZRIYCgdjb250ZW50GAIgASgJUg'
    'djb250ZW50EhkKBW1vZGVsGAMgASgJSABSBW1vZGVsiAEBEiwKD2NvbnZlcnNhdGlvbl9pZBgE'
    'IAEoCUgBUg5jb252ZXJzYXRpb25JZIgBARIWCgZldmVudHMYBSABKAhSBmV2ZW50cxIuCghtZX'
    'NzYWdlcxgGIAMoCzISLmt3YWFpLnYxLkNoYXRUdXJuUghtZXNzYWdlcxIlCg5jb250aW51ZV9m'
    'aW5hbBgHIAEoCFINY29udGludWVGaW5hbEIICgZfbW9kZWxCEgoQX2NvbnZlcnNhdGlvbl9pZA'
    '==');

@$core.Deprecated('Use chatTurnDescriptor instead')
const ChatTurn$json = {
  '1': 'ChatTurn',
  '2': [
    {'1': 'role', '3': 1, '4': 1, '5': 9, '10': 'role'},
    {'1': 'content', '3': 2, '4': 1, '5': 9, '10': 'content'},
  ],
};

/// Descriptor for `ChatTurn`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List chatTurnDescriptor = $convert.base64Decode(
    'CghDaGF0VHVybhISCgRyb2xlGAEgASgJUgRyb2xlEhgKB2NvbnRlbnQYAiABKAlSB2NvbnRlbn'
    'Q=');

@$core.Deprecated('Use statusRequestDescriptor instead')
const StatusRequest$json = {
  '1': 'StatusRequest',
};

/// Descriptor for `StatusRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List statusRequestDescriptor =
    $convert.base64Decode('Cg1TdGF0dXNSZXF1ZXN0');

@$core.Deprecated('Use statusReplyDescriptor instead')
const StatusReply$json = {
  '1': 'StatusReply',
  '2': [
    {'1': 'server_time', '3': 1, '4': 1, '5': 9, '10': 'serverTime'},
    {'1': 'model', '3': 2, '4': 1, '5': 9, '10': 'model'},
    {'1': 'shard_ready', '3': 3, '4': 1, '5': 8, '10': 'shardReady'},
    {'1': 'peer_count', '3': 4, '4': 1, '5': 13, '10': 'peerCount'},
    {'1': 'uptime_secs', '3': 5, '4': 1, '5': 4, '10': 'uptimeSecs'},
    {'1': 'version', '3': 6, '4': 1, '5': 9, '10': 'version'},
    {'1': 'bootstrap_total', '3': 7, '4': 1, '5': 13, '10': 'bootstrapTotal'},
    {
      '1': 'bootstrap_reachable',
      '3': 8,
      '4': 1,
      '5': 13,
      '10': 'bootstrapReachable'
    },
  ],
};

/// Descriptor for `StatusReply`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List statusReplyDescriptor = $convert.base64Decode(
    'CgtTdGF0dXNSZXBseRIfCgtzZXJ2ZXJfdGltZRgBIAEoCVIKc2VydmVyVGltZRIUCgVtb2RlbB'
    'gCIAEoCVIFbW9kZWwSHwoLc2hhcmRfcmVhZHkYAyABKAhSCnNoYXJkUmVhZHkSHQoKcGVlcl9j'
    'b3VudBgEIAEoDVIJcGVlckNvdW50Eh8KC3VwdGltZV9zZWNzGAUgASgEUgp1cHRpbWVTZWNzEh'
    'gKB3ZlcnNpb24YBiABKAlSB3ZlcnNpb24SJwoPYm9vdHN0cmFwX3RvdGFsGAcgASgNUg5ib290'
    'c3RyYXBUb3RhbBIvChNib290c3RyYXBfcmVhY2hhYmxlGAggASgNUhJib290c3RyYXBSZWFjaG'
    'FibGU=');

@$core.Deprecated('Use blockCoverageRequestDescriptor instead')
const BlockCoverageRequest$json = {
  '1': 'BlockCoverageRequest',
  '2': [
    {
      '1': 'dht_prefix',
      '3': 1,
      '4': 1,
      '5': 9,
      '9': 0,
      '10': 'dhtPrefix',
      '17': true
    },
    {
      '1': 'total_blocks',
      '3': 2,
      '4': 1,
      '5': 13,
      '9': 1,
      '10': 'totalBlocks',
      '17': true
    },
    {'1': 'subscribe', '3': 3, '4': 1, '5': 8, '10': 'subscribe'},
    {'1': 'interval_secs', '3': 4, '4': 1, '5': 13, '10': 'intervalSecs'},
  ],
  '8': [
    {'1': '_dht_prefix'},
    {'1': '_total_blocks'},
  ],
};

/// Descriptor for `BlockCoverageRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List blockCoverageRequestDescriptor = $convert.base64Decode(
    'ChRCbG9ja0NvdmVyYWdlUmVxdWVzdBIiCgpkaHRfcHJlZml4GAEgASgJSABSCWRodFByZWZpeI'
    'gBARImCgx0b3RhbF9ibG9ja3MYAiABKA1IAVILdG90YWxCbG9ja3OIAQESHAoJc3Vic2NyaWJl'
    'GAMgASgIUglzdWJzY3JpYmUSIwoNaW50ZXJ2YWxfc2VjcxgEIAEoDVIMaW50ZXJ2YWxTZWNzQg'
    '0KC19kaHRfcHJlZml4Qg8KDV90b3RhbF9ibG9ja3M=');

@$core.Deprecated('Use blockPeerDescriptor instead')
const BlockPeer$json = {
  '1': 'BlockPeer',
  '2': [
    {'1': 'peer_id', '3': 1, '4': 1, '5': 9, '10': 'peerId'},
    {'1': 'start_block', '3': 2, '4': 1, '5': 13, '10': 'startBlock'},
    {'1': 'end_block', '3': 3, '4': 1, '5': 13, '10': 'endBlock'},
    {'1': 'public_name', '3': 4, '4': 1, '5': 9, '10': 'publicName'},
    {'1': 'throughput', '3': 5, '4': 1, '5': 1, '10': 'throughput'},
    {'1': 'trust_score', '3': 6, '4': 1, '5': 1, '10': 'trustScore'},
    {'1': 'trust_tier', '3': 7, '4': 1, '5': 9, '10': 'trustTier'},
    {'1': 'is_self', '3': 8, '4': 1, '5': 8, '10': 'isSelf'},
  ],
};

/// Descriptor for `BlockPeer`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List blockPeerDescriptor = $convert.base64Decode(
    'CglCbG9ja1BlZXISFwoHcGVlcl9pZBgBIAEoCVIGcGVlcklkEh8KC3N0YXJ0X2Jsb2NrGAIgAS'
    'gNUgpzdGFydEJsb2NrEhsKCWVuZF9ibG9jaxgDIAEoDVIIZW5kQmxvY2sSHwoLcHVibGljX25h'
    'bWUYBCABKAlSCnB1YmxpY05hbWUSHgoKdGhyb3VnaHB1dBgFIAEoAVIKdGhyb3VnaHB1dBIfCg'
    't0cnVzdF9zY29yZRgGIAEoAVIKdHJ1c3RTY29yZRIdCgp0cnVzdF90aWVyGAcgASgJUgl0cnVz'
    'dFRpZXISFwoHaXNfc2VsZhgIIAEoCFIGaXNTZWxm');

@$core.Deprecated('Use blockCoverageUpdateDescriptor instead')
const BlockCoverageUpdate$json = {
  '1': 'BlockCoverageUpdate',
  '2': [
    {'1': 'server_time', '3': 1, '4': 1, '5': 9, '10': 'serverTime'},
    {'1': 'model', '3': 2, '4': 1, '5': 9, '10': 'model'},
    {'1': 'dht_prefix', '3': 3, '4': 1, '5': 9, '10': 'dhtPrefix'},
    {'1': 'total_blocks', '3': 4, '4': 1, '5': 13, '10': 'totalBlocks'},
    {'1': 'covered_blocks', '3': 5, '4': 1, '5': 13, '10': 'coveredBlocks'},
    {'1': 'full_coverage', '3': 6, '4': 1, '5': 8, '10': 'fullCoverage'},
    {
      '1': 'peers',
      '3': 7,
      '4': 3,
      '5': 11,
      '6': '.kwaai.v1.BlockPeer',
      '10': 'peers'
    },
  ],
};

/// Descriptor for `BlockCoverageUpdate`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List blockCoverageUpdateDescriptor = $convert.base64Decode(
    'ChNCbG9ja0NvdmVyYWdlVXBkYXRlEh8KC3NlcnZlcl90aW1lGAEgASgJUgpzZXJ2ZXJUaW1lEh'
    'QKBW1vZGVsGAIgASgJUgVtb2RlbBIdCgpkaHRfcHJlZml4GAMgASgJUglkaHRQcmVmaXgSIQoM'
    'dG90YWxfYmxvY2tzGAQgASgNUgt0b3RhbEJsb2NrcxIlCg5jb3ZlcmVkX2Jsb2NrcxgFIAEoDV'
    'INY292ZXJlZEJsb2NrcxIjCg1mdWxsX2NvdmVyYWdlGAYgASgIUgxmdWxsQ292ZXJhZ2USKQoF'
    'cGVlcnMYByADKAsyEy5rd2FhaS52MS5CbG9ja1BlZXJSBXBlZXJz');

@$core.Deprecated('Use networkRequestDescriptor instead')
const NetworkRequest$json = {
  '1': 'NetworkRequest',
  '2': [
    {'1': 'subscribe', '3': 1, '4': 1, '5': 8, '10': 'subscribe'},
    {'1': 'interval_secs', '3': 2, '4': 1, '5': 13, '10': 'intervalSecs'},
  ],
};

/// Descriptor for `NetworkRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List networkRequestDescriptor = $convert.base64Decode(
    'Cg5OZXR3b3JrUmVxdWVzdBIcCglzdWJzY3JpYmUYASABKAhSCXN1YnNjcmliZRIjCg1pbnRlcn'
    'ZhbF9zZWNzGAIgASgNUgxpbnRlcnZhbFNlY3M=');

@$core.Deprecated('Use connectedPeerDescriptor instead')
const ConnectedPeer$json = {
  '1': 'ConnectedPeer',
  '2': [
    {'1': 'peer_id', '3': 1, '4': 1, '5': 9, '10': 'peerId'},
    {'1': 'addr', '3': 2, '4': 1, '5': 9, '10': 'addr'},
    {
      '1': 'kind',
      '3': 3,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.PeerConnKind',
      '10': 'kind'
    },
    {'1': 'direction', '3': 4, '4': 1, '5': 9, '10': 'direction'},
    {'1': 'is_bootstrap', '3': 5, '4': 1, '5': 8, '10': 'isBootstrap'},
    {'1': 'is_trusted_relay', '3': 6, '4': 1, '5': 8, '10': 'isTrustedRelay'},
    {'1': 'protocols', '3': 7, '4': 3, '5': 9, '10': 'protocols'},
    {'1': 'rtt_ms', '3': 8, '4': 1, '5': 13, '10': 'rttMs'},
    {'1': 'agent_version', '3': 9, '4': 1, '5': 9, '10': 'agentVersion'},
    {'1': 'via', '3': 11, '4': 1, '5': 9, '10': 'via'},
    {'1': 'dcutr', '3': 10, '4': 1, '5': 8, '10': 'dcutr'},
    {
      '1': 'dht_role',
      '3': 12,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.DhtRole',
      '10': 'dhtRole'
    },
  ],
};

/// Descriptor for `ConnectedPeer`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List connectedPeerDescriptor = $convert.base64Decode(
    'Cg1Db25uZWN0ZWRQZWVyEhcKB3BlZXJfaWQYASABKAlSBnBlZXJJZBISCgRhZGRyGAIgASgJUg'
    'RhZGRyEioKBGtpbmQYAyABKA4yFi5rd2FhaS52MS5QZWVyQ29ubktpbmRSBGtpbmQSHAoJZGly'
    'ZWN0aW9uGAQgASgJUglkaXJlY3Rpb24SIQoMaXNfYm9vdHN0cmFwGAUgASgIUgtpc0Jvb3RzdH'
    'JhcBIoChBpc190cnVzdGVkX3JlbGF5GAYgASgIUg5pc1RydXN0ZWRSZWxheRIcCglwcm90b2Nv'
    'bHMYByADKAlSCXByb3RvY29scxIVCgZydHRfbXMYCCABKA1SBXJ0dE1zEiMKDWFnZW50X3Zlcn'
    'Npb24YCSABKAlSDGFnZW50VmVyc2lvbhIQCgN2aWEYCyABKAlSA3ZpYRIUCgVkY3V0chgKIAEo'
    'CFIFZGN1dHISLAoIZGh0X3JvbGUYDCABKA4yES5rd2FhaS52MS5EaHRSb2xlUgdkaHRSb2xl');

@$core.Deprecated('Use routingPeerDescriptor instead')
const RoutingPeer$json = {
  '1': 'RoutingPeer',
  '2': [
    {'1': 'peer_id', '3': 1, '4': 1, '5': 9, '10': 'peerId'},
    {'1': 'connected', '3': 2, '4': 1, '5': 8, '10': 'connected'},
    {'1': 'is_bootstrap', '3': 3, '4': 1, '5': 8, '10': 'isBootstrap'},
    {'1': 'addrs', '3': 4, '4': 3, '5': 9, '10': 'addrs'},
    {
      '1': 'kad_status',
      '3': 5,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.KadStatus',
      '10': 'kadStatus'
    },
    {'1': 'bucket', '3': 6, '4': 1, '5': 13, '10': 'bucket'},
    {'1': 'bucket_entries', '3': 7, '4': 1, '5': 13, '10': 'bucketEntries'},
    {'1': 'bucket_capacity', '3': 8, '4': 1, '5': 13, '10': 'bucketCapacity'},
    {'1': 'bucket_pending', '3': 9, '4': 1, '5': 8, '10': 'bucketPending'},
    {'1': 'distance', '3': 10, '4': 1, '5': 9, '10': 'distance'},
    {
      '1': 'last_contact_secs',
      '3': 11,
      '4': 1,
      '5': 13,
      '9': 0,
      '10': 'lastContactSecs',
      '17': true
    },
  ],
  '8': [
    {'1': '_last_contact_secs'},
  ],
};

/// Descriptor for `RoutingPeer`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List routingPeerDescriptor = $convert.base64Decode(
    'CgtSb3V0aW5nUGVlchIXCgdwZWVyX2lkGAEgASgJUgZwZWVySWQSHAoJY29ubmVjdGVkGAIgAS'
    'gIUgljb25uZWN0ZWQSIQoMaXNfYm9vdHN0cmFwGAMgASgIUgtpc0Jvb3RzdHJhcBIUCgVhZGRy'
    'cxgEIAMoCVIFYWRkcnMSMgoKa2FkX3N0YXR1cxgFIAEoDjITLmt3YWFpLnYxLkthZFN0YXR1c1'
    'IJa2FkU3RhdHVzEhYKBmJ1Y2tldBgGIAEoDVIGYnVja2V0EiUKDmJ1Y2tldF9lbnRyaWVzGAcg'
    'ASgNUg1idWNrZXRFbnRyaWVzEicKD2J1Y2tldF9jYXBhY2l0eRgIIAEoDVIOYnVja2V0Q2FwYW'
    'NpdHkSJQoOYnVja2V0X3BlbmRpbmcYCSABKAhSDWJ1Y2tldFBlbmRpbmcSGgoIZGlzdGFuY2UY'
    'CiABKAlSCGRpc3RhbmNlEi8KEWxhc3RfY29udGFjdF9zZWNzGAsgASgNSABSD2xhc3RDb250YW'
    'N0U2Vjc4gBAUIUChJfbGFzdF9jb250YWN0X3NlY3M=');

@$core.Deprecated('Use selfStatusDescriptor instead')
const SelfStatus$json = {
  '1': 'SelfStatus',
  '2': [
    {'1': 'peer_id', '3': 1, '4': 1, '5': 9, '10': 'peerId'},
    {'1': 'reachability', '3': 2, '4': 1, '5': 9, '10': 'reachability'},
    {
      '1': 'reachability_source',
      '3': 3,
      '4': 1,
      '5': 9,
      '10': 'reachabilitySource'
    },
    {'1': 'using_relay', '3': 4, '4': 1, '5': 8, '10': 'usingRelay'},
    {'1': 'announceable', '3': 5, '4': 1, '5': 8, '10': 'announceable'},
    {'1': 'listen_addrs', '3': 6, '4': 3, '5': 9, '10': 'listenAddrs'},
    {'1': 'observed_addrs', '3': 7, '4': 3, '5': 9, '10': 'observedAddrs'},
    {'1': 'relay_addrs', '3': 8, '4': 3, '5': 9, '10': 'relayAddrs'},
    {'1': 'local_protocols', '3': 9, '4': 3, '5': 9, '10': 'localProtocols'},
    {'1': 'ipv6', '3': 10, '4': 1, '5': 9, '10': 'ipv6'},
  ],
};

/// Descriptor for `SelfStatus`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List selfStatusDescriptor = $convert.base64Decode(
    'CgpTZWxmU3RhdHVzEhcKB3BlZXJfaWQYASABKAlSBnBlZXJJZBIiCgxyZWFjaGFiaWxpdHkYAi'
    'ABKAlSDHJlYWNoYWJpbGl0eRIvChNyZWFjaGFiaWxpdHlfc291cmNlGAMgASgJUhJyZWFjaGFi'
    'aWxpdHlTb3VyY2USHwoLdXNpbmdfcmVsYXkYBCABKAhSCnVzaW5nUmVsYXkSIgoMYW5ub3VuY2'
    'VhYmxlGAUgASgIUgxhbm5vdW5jZWFibGUSIQoMbGlzdGVuX2FkZHJzGAYgAygJUgtsaXN0ZW5B'
    'ZGRycxIlCg5vYnNlcnZlZF9hZGRycxgHIAMoCVINb2JzZXJ2ZWRBZGRycxIfCgtyZWxheV9hZG'
    'RycxgIIAMoCVIKcmVsYXlBZGRycxInCg9sb2NhbF9wcm90b2NvbHMYCSADKAlSDmxvY2FsUHJv'
    'dG9jb2xzEhIKBGlwdjYYCiABKAlSBGlwdjY=');

@$core.Deprecated('Use networkUpdateDescriptor instead')
const NetworkUpdate$json = {
  '1': 'NetworkUpdate',
  '2': [
    {'1': 'server_time', '3': 1, '4': 1, '5': 9, '10': 'serverTime'},
    {
      '1': 'reason',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.UpdateReason',
      '10': 'reason'
    },
    {
      '1': 'self_status',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.SelfStatus',
      '10': 'selfStatus'
    },
    {
      '1': 'connected',
      '3': 4,
      '4': 3,
      '5': 11,
      '6': '.kwaai.v1.ConnectedPeer',
      '10': 'connected'
    },
    {
      '1': 'routing',
      '3': 5,
      '4': 3,
      '5': 11,
      '6': '.kwaai.v1.RoutingPeer',
      '10': 'routing'
    },
    {'1': 'bootstrap_total', '3': 6, '4': 1, '5': 13, '10': 'bootstrapTotal'},
    {
      '1': 'bootstrap_reachable',
      '3': 7,
      '4': 1,
      '5': 13,
      '10': 'bootstrapReachable'
    },
  ],
};

/// Descriptor for `NetworkUpdate`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List networkUpdateDescriptor = $convert.base64Decode(
    'Cg1OZXR3b3JrVXBkYXRlEh8KC3NlcnZlcl90aW1lGAEgASgJUgpzZXJ2ZXJUaW1lEi4KBnJlYX'
    'NvbhgCIAEoDjIWLmt3YWFpLnYxLlVwZGF0ZVJlYXNvblIGcmVhc29uEjUKC3NlbGZfc3RhdHVz'
    'GAMgASgLMhQua3dhYWkudjEuU2VsZlN0YXR1c1IKc2VsZlN0YXR1cxI1Cgljb25uZWN0ZWQYBC'
    'ADKAsyFy5rd2FhaS52MS5Db25uZWN0ZWRQZWVyUgljb25uZWN0ZWQSLwoHcm91dGluZxgFIAMo'
    'CzIVLmt3YWFpLnYxLlJvdXRpbmdQZWVyUgdyb3V0aW5nEicKD2Jvb3RzdHJhcF90b3RhbBgGIA'
    'EoDVIOYm9vdHN0cmFwVG90YWwSLwoTYm9vdHN0cmFwX3JlYWNoYWJsZRgHIAEoDVISYm9vdHN0'
    'cmFwUmVhY2hhYmxl');

@$core.Deprecated('Use storageDiscoveryRequestDescriptor instead')
const StorageDiscoveryRequest$json = {
  '1': 'StorageDiscoveryRequest',
  '2': [
    {'1': 'subscribe', '3': 1, '4': 1, '5': 8, '10': 'subscribe'},
    {'1': 'interval_secs', '3': 2, '4': 1, '5': 13, '10': 'intervalSecs'},
    {'1': 'skip_probes', '3': 3, '4': 1, '5': 8, '10': 'skipProbes'},
  ],
};

/// Descriptor for `StorageDiscoveryRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List storageDiscoveryRequestDescriptor = $convert.base64Decode(
    'ChdTdG9yYWdlRGlzY292ZXJ5UmVxdWVzdBIcCglzdWJzY3JpYmUYASABKAhSCXN1YnNjcmliZR'
    'IjCg1pbnRlcnZhbF9zZWNzGAIgASgNUgxpbnRlcnZhbFNlY3MSHwoLc2tpcF9wcm9iZXMYAyAB'
    'KAhSCnNraXBQcm9iZXM=');

@$core.Deprecated('Use storagePeerDescriptor instead')
const StoragePeer$json = {
  '1': 'StoragePeer',
  '2': [
    {'1': 'peer_id', '3': 1, '4': 1, '5': 9, '10': 'peerId'},
    {'1': 'public_name', '3': 2, '4': 1, '5': 9, '10': 'publicName'},
    {'1': 'mode', '3': 3, '4': 1, '5': 9, '10': 'mode'},
    {'1': 'vpk_version', '3': 4, '4': 1, '5': 9, '10': 'vpkVersion'},
    {'1': 'capacity_gb', '3': 5, '4': 1, '5': 1, '10': 'capacityGb'},
    {'1': 'tenant_count', '3': 6, '4': 1, '5': 13, '10': 'tenantCount'},
    {
      '1': 'reachability',
      '3': 7,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.StorageReachability',
      '10': 'reachability'
    },
    {'1': 'capacity_gb_free', '3': 8, '4': 1, '5': 1, '10': 'capacityGbFree'},
    {'1': 'trust_score', '3': 9, '4': 1, '5': 1, '10': 'trustScore'},
    {'1': 'trust_tier', '3': 10, '4': 1, '5': 9, '10': 'trustTier'},
  ],
};

/// Descriptor for `StoragePeer`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List storagePeerDescriptor = $convert.base64Decode(
    'CgtTdG9yYWdlUGVlchIXCgdwZWVyX2lkGAEgASgJUgZwZWVySWQSHwoLcHVibGljX25hbWUYAi'
    'ABKAlSCnB1YmxpY05hbWUSEgoEbW9kZRgDIAEoCVIEbW9kZRIfCgt2cGtfdmVyc2lvbhgEIAEo'
    'CVIKdnBrVmVyc2lvbhIfCgtjYXBhY2l0eV9nYhgFIAEoAVIKY2FwYWNpdHlHYhIhCgx0ZW5hbn'
    'RfY291bnQYBiABKA1SC3RlbmFudENvdW50EkEKDHJlYWNoYWJpbGl0eRgHIAEoDjIdLmt3YWFp'
    'LnYxLlN0b3JhZ2VSZWFjaGFiaWxpdHlSDHJlYWNoYWJpbGl0eRIoChBjYXBhY2l0eV9nYl9mcm'
    'VlGAggASgBUg5jYXBhY2l0eUdiRnJlZRIfCgt0cnVzdF9zY29yZRgJIAEoAVIKdHJ1c3RTY29y'
    'ZRIdCgp0cnVzdF90aWVyGAogASgJUgl0cnVzdFRpZXI=');

@$core.Deprecated('Use storageUpdateDescriptor instead')
const StorageUpdate$json = {
  '1': 'StorageUpdate',
  '2': [
    {'1': 'server_time', '3': 1, '4': 1, '5': 9, '10': 'serverTime'},
    {'1': 'probes_pending', '3': 2, '4': 1, '5': 8, '10': 'probesPending'},
    {
      '1': 'peers',
      '3': 3,
      '4': 3,
      '5': 11,
      '6': '.kwaai.v1.StoragePeer',
      '10': 'peers'
    },
  ],
};

/// Descriptor for `StorageUpdate`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List storageUpdateDescriptor = $convert.base64Decode(
    'Cg1TdG9yYWdlVXBkYXRlEh8KC3NlcnZlcl90aW1lGAEgASgJUgpzZXJ2ZXJUaW1lEiUKDnByb2'
    'Jlc19wZW5kaW5nGAIgASgIUg1wcm9iZXNQZW5kaW5nEisKBXBlZXJzGAMgAygLMhUua3dhYWku'
    'djEuU3RvcmFnZVBlZXJSBXBlZXJz');

@$core.Deprecated('Use connectRequestDescriptor instead')
const ConnectRequest$json = {
  '1': 'ConnectRequest',
  '2': [
    {'1': 'peer_id', '3': 1, '4': 1, '5': 9, '10': 'peerId'},
  ],
};

/// Descriptor for `ConnectRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List connectRequestDescriptor = $convert
    .base64Decode('Cg5Db25uZWN0UmVxdWVzdBIXCgdwZWVyX2lkGAEgASgJUgZwZWVySWQ=');

@$core.Deprecated('Use connectReplyDescriptor instead')
const ConnectReply$json = {
  '1': 'ConnectReply',
  '2': [
    {'1': 'connected', '3': 1, '4': 1, '5': 8, '10': 'connected'},
    {'1': 'error', '3': 2, '4': 1, '5': 9, '10': 'error'},
  ],
};

/// Descriptor for `ConnectReply`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List connectReplyDescriptor = $convert.base64Decode(
    'CgxDb25uZWN0UmVwbHkSHAoJY29ubmVjdGVkGAEgASgIUgljb25uZWN0ZWQSFAoFZXJyb3IYAi'
    'ABKAlSBWVycm9y');

@$core.Deprecated('Use inferenceHopDescriptor instead')
const InferenceHop$json = {
  '1': 'InferenceHop',
  '2': [
    {'1': 'peer_id', '3': 1, '4': 1, '5': 9, '10': 'peerId'},
    {'1': 'peer_name', '3': 2, '4': 1, '5': 9, '10': 'peerName'},
    {'1': 'block_start', '3': 3, '4': 1, '5': 13, '10': 'blockStart'},
    {'1': 'block_end', '3': 4, '4': 1, '5': 13, '10': 'blockEnd'},
    {'1': 'is_self', '3': 5, '4': 1, '5': 8, '10': 'isSelf'},
    {
      '1': 'trust_score',
      '3': 6,
      '4': 1,
      '5': 1,
      '9': 0,
      '10': 'trustScore',
      '17': true
    },
    {'1': 'throughput', '3': 7, '4': 1, '5': 1, '10': 'throughput'},
  ],
  '8': [
    {'1': '_trust_score'},
  ],
};

/// Descriptor for `InferenceHop`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List inferenceHopDescriptor = $convert.base64Decode(
    'CgxJbmZlcmVuY2VIb3ASFwoHcGVlcl9pZBgBIAEoCVIGcGVlcklkEhsKCXBlZXJfbmFtZRgCIA'
    'EoCVIIcGVlck5hbWUSHwoLYmxvY2tfc3RhcnQYAyABKA1SCmJsb2NrU3RhcnQSGwoJYmxvY2tf'
    'ZW5kGAQgASgNUghibG9ja0VuZBIXCgdpc19zZWxmGAUgASgIUgZpc1NlbGYSJAoLdHJ1c3Rfc2'
    'NvcmUYBiABKAFIAFIKdHJ1c3RTY29yZYgBARIeCgp0aHJvdWdocHV0GAcgASgBUgp0aHJvdWdo'
    'cHV0Qg4KDF90cnVzdF9zY29yZQ==');

@$core.Deprecated('Use inferenceEventDescriptor instead')
const InferenceEvent$json = {
  '1': 'InferenceEvent',
  '2': [
    {'1': 'elapsed_ms', '3': 1, '4': 1, '5': 4, '10': 'elapsedMs'},
    {
      '1': 'phase',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.InferencePhase',
      '10': 'phase'
    },
    {'1': 'message', '3': 3, '4': 1, '5': 9, '10': 'message'},
    {'1': 'peer_id', '3': 10, '4': 1, '5': 9, '10': 'peerId'},
    {'1': 'peer_name', '3': 11, '4': 1, '5': 9, '10': 'peerName'},
    {'1': 'is_self', '3': 12, '4': 1, '5': 8, '10': 'isSelf'},
    {
      '1': 'block_start',
      '3': 20,
      '4': 1,
      '5': 13,
      '9': 0,
      '10': 'blockStart',
      '17': true
    },
    {
      '1': 'block_end',
      '3': 21,
      '4': 1,
      '5': 13,
      '9': 1,
      '10': 'blockEnd',
      '17': true
    },
    {
      '1': 'total_blocks',
      '3': 22,
      '4': 1,
      '5': 13,
      '9': 2,
      '10': 'totalBlocks',
      '17': true
    },
    {
      '1': 'covered_blocks',
      '3': 23,
      '4': 1,
      '5': 13,
      '9': 3,
      '10': 'coveredBlocks',
      '17': true
    },
    {
      '1': 'duration_ms',
      '3': 30,
      '4': 1,
      '5': 1,
      '9': 4,
      '10': 'durationMs',
      '17': true
    },
    {
      '1': 'token_index',
      '3': 40,
      '4': 1,
      '5': 13,
      '9': 5,
      '10': 'tokenIndex',
      '17': true
    },
    {'1': 'is_prefill', '3': 41, '4': 1, '5': 8, '10': 'isPrefill'},
    {
      '1': 'candidate_index',
      '3': 42,
      '4': 1,
      '5': 13,
      '9': 6,
      '10': 'candidateIndex',
      '17': true
    },
    {
      '1': 'attempt',
      '3': 43,
      '4': 1,
      '5': 13,
      '9': 7,
      '10': 'attempt',
      '17': true
    },
    {'1': 'ok', '3': 44, '4': 1, '5': 8, '10': 'ok'},
    {'1': 'session_id', '3': 45, '4': 1, '5': 9, '10': 'sessionId'},
    {
      '1': 'seq_pos',
      '3': 46,
      '4': 1,
      '5': 13,
      '9': 8,
      '10': 'seqPos',
      '17': true
    },
    {
      '1': 'failure',
      '3': 50,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.HopFailure',
      '10': 'failure'
    },
    {'1': 'model', '3': 60, '4': 1, '5': 9, '10': 'model'},
    {'1': 'dht_prefix', '3': 61, '4': 1, '5': 9, '10': 'dhtPrefix'},
    {
      '1': 'peer_count',
      '3': 62,
      '4': 1,
      '5': 13,
      '9': 9,
      '10': 'peerCount',
      '17': true
    },
    {'1': 'circuit_id', '3': 63, '4': 1, '5': 9, '10': 'circuitId'},
    {
      '1': 'hops',
      '3': 70,
      '4': 3,
      '5': 11,
      '6': '.kwaai.v1.InferenceHop',
      '10': 'hops'
    },
    {
      '1': 'dropped_events',
      '3': 80,
      '4': 1,
      '5': 13,
      '9': 10,
      '10': 'droppedEvents',
      '17': true
    },
  ],
  '8': [
    {'1': '_block_start'},
    {'1': '_block_end'},
    {'1': '_total_blocks'},
    {'1': '_covered_blocks'},
    {'1': '_duration_ms'},
    {'1': '_token_index'},
    {'1': '_candidate_index'},
    {'1': '_attempt'},
    {'1': '_seq_pos'},
    {'1': '_peer_count'},
    {'1': '_dropped_events'},
  ],
};

/// Descriptor for `InferenceEvent`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List inferenceEventDescriptor = $convert.base64Decode(
    'Cg5JbmZlcmVuY2VFdmVudBIdCgplbGFwc2VkX21zGAEgASgEUgllbGFwc2VkTXMSLgoFcGhhc2'
    'UYAiABKA4yGC5rd2FhaS52MS5JbmZlcmVuY2VQaGFzZVIFcGhhc2USGAoHbWVzc2FnZRgDIAEo'
    'CVIHbWVzc2FnZRIXCgdwZWVyX2lkGAogASgJUgZwZWVySWQSGwoJcGVlcl9uYW1lGAsgASgJUg'
    'hwZWVyTmFtZRIXCgdpc19zZWxmGAwgASgIUgZpc1NlbGYSJAoLYmxvY2tfc3RhcnQYFCABKA1I'
    'AFIKYmxvY2tTdGFydIgBARIgCglibG9ja19lbmQYFSABKA1IAVIIYmxvY2tFbmSIAQESJgoMdG'
    '90YWxfYmxvY2tzGBYgASgNSAJSC3RvdGFsQmxvY2tziAEBEioKDmNvdmVyZWRfYmxvY2tzGBcg'
    'ASgNSANSDWNvdmVyZWRCbG9ja3OIAQESJAoLZHVyYXRpb25fbXMYHiABKAFIBFIKZHVyYXRpb2'
    '5Nc4gBARIkCgt0b2tlbl9pbmRleBgoIAEoDUgFUgp0b2tlbkluZGV4iAEBEh0KCmlzX3ByZWZp'
    'bGwYKSABKAhSCWlzUHJlZmlsbBIsCg9jYW5kaWRhdGVfaW5kZXgYKiABKA1IBlIOY2FuZGlkYX'
    'RlSW5kZXiIAQESHQoHYXR0ZW1wdBgrIAEoDUgHUgdhdHRlbXB0iAEBEg4KAm9rGCwgASgIUgJv'
    'axIdCgpzZXNzaW9uX2lkGC0gASgJUglzZXNzaW9uSWQSHAoHc2VxX3BvcxguIAEoDUgIUgZzZX'
    'FQb3OIAQESLgoHZmFpbHVyZRgyIAEoDjIULmt3YWFpLnYxLkhvcEZhaWx1cmVSB2ZhaWx1cmUS'
    'FAoFbW9kZWwYPCABKAlSBW1vZGVsEh0KCmRodF9wcmVmaXgYPSABKAlSCWRodFByZWZpeBIiCg'
    'pwZWVyX2NvdW50GD4gASgNSAlSCXBlZXJDb3VudIgBARIdCgpjaXJjdWl0X2lkGD8gASgJUglj'
    'aXJjdWl0SWQSKgoEaG9wcxhGIAMoCzIWLmt3YWFpLnYxLkluZmVyZW5jZUhvcFIEaG9wcxIqCg'
    '5kcm9wcGVkX2V2ZW50cxhQIAEoDUgKUg1kcm9wcGVkRXZlbnRziAEBQg4KDF9ibG9ja19zdGFy'
    'dEIMCgpfYmxvY2tfZW5kQg8KDV90b3RhbF9ibG9ja3NCEQoPX2NvdmVyZWRfYmxvY2tzQg4KDF'
    '9kdXJhdGlvbl9tc0IOCgxfdG9rZW5faW5kZXhCEgoQX2NhbmRpZGF0ZV9pbmRleEIKCghfYXR0'
    'ZW1wdEIKCghfc2VxX3Bvc0INCgtfcGVlcl9jb3VudEIRCg9fZHJvcHBlZF9ldmVudHM=');

@$core.Deprecated('Use ragKbDescriptor instead')
const RagKb$json = {
  '1': 'RagKb',
  '2': [
    {'1': 'name', '3': 1, '4': 1, '5': 9, '10': 'name'},
    {'1': 'embed_model', '3': 2, '4': 1, '5': 9, '10': 'embedModel'},
    {'1': 'remote', '3': 3, '4': 1, '5': 8, '10': 'remote'},
    {
      '1': 'documents',
      '3': 4,
      '4': 3,
      '5': 11,
      '6': '.kwaai.v1.RagDoc',
      '10': 'documents'
    },
  ],
};

/// Descriptor for `RagKb`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragKbDescriptor = $convert.base64Decode(
    'CgVSYWdLYhISCgRuYW1lGAEgASgJUgRuYW1lEh8KC2VtYmVkX21vZGVsGAIgASgJUgplbWJlZE'
    '1vZGVsEhYKBnJlbW90ZRgDIAEoCFIGcmVtb3RlEi4KCWRvY3VtZW50cxgEIAMoCzIQLmt3YWFp'
    'LnYxLlJhZ0RvY1IJZG9jdW1lbnRz');

@$core.Deprecated('Use ragDocDescriptor instead')
const RagDoc$json = {
  '1': 'RagDoc',
  '2': [
    {'1': 'name', '3': 1, '4': 1, '5': 9, '10': 'name'},
    {'1': 'chunks', '3': 2, '4': 1, '5': 13, '10': 'chunks'},
  ],
};

/// Descriptor for `RagDoc`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragDocDescriptor = $convert.base64Decode(
    'CgZSYWdEb2MSEgoEbmFtZRgBIAEoCVIEbmFtZRIWCgZjaHVua3MYAiABKA1SBmNodW5rcw==');

@$core.Deprecated('Use ragStatusRequestDescriptor instead')
const RagStatusRequest$json = {
  '1': 'RagStatusRequest',
};

/// Descriptor for `RagStatusRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragStatusRequestDescriptor =
    $convert.base64Decode('ChBSYWdTdGF0dXNSZXF1ZXN0');

@$core.Deprecated('Use ragStatusUpdateDescriptor instead')
const RagStatusUpdate$json = {
  '1': 'RagStatusUpdate',
  '2': [
    {'1': 'kbs', '3': 1, '4': 3, '5': 11, '6': '.kwaai.v1.RagKb', '10': 'kbs'},
  ],
};

/// Descriptor for `RagStatusUpdate`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragStatusUpdateDescriptor = $convert.base64Decode(
    'Cg9SYWdTdGF0dXNVcGRhdGUSIQoDa2JzGAEgAygLMg8ua3dhYWkudjEuUmFnS2JSA2ticw==');

@$core.Deprecated('Use ragInitRequestDescriptor instead')
const RagInitRequest$json = {
  '1': 'RagInitRequest',
  '2': [
    {'1': 'kb', '3': 1, '4': 1, '5': 9, '10': 'kb'},
    {'1': 'embed_model', '3': 2, '4': 1, '5': 9, '10': 'embedModel'},
  ],
};

/// Descriptor for `RagInitRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragInitRequestDescriptor = $convert.base64Decode(
    'Cg5SYWdJbml0UmVxdWVzdBIOCgJrYhgBIAEoCVICa2ISHwoLZW1iZWRfbW9kZWwYAiABKAlSCm'
    'VtYmVkTW9kZWw=');

@$core.Deprecated('Use ragInitReplyDescriptor instead')
const RagInitReply$json = {
  '1': 'RagInitReply',
  '2': [
    {'1': 'kb', '3': 1, '4': 1, '5': 11, '6': '.kwaai.v1.RagKb', '10': 'kb'},
  ],
};

/// Descriptor for `RagInitReply`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragInitReplyDescriptor = $convert.base64Decode(
    'CgxSYWdJbml0UmVwbHkSHwoCa2IYASABKAsyDy5rd2FhaS52MS5SYWdLYlICa2I=');

@$core.Deprecated('Use ragIngestRequestDescriptor instead')
const RagIngestRequest$json = {
  '1': 'RagIngestRequest',
  '2': [
    {'1': 'kb', '3': 1, '4': 1, '5': 9, '10': 'kb'},
    {'1': 'doc_name', '3': 2, '4': 1, '5': 9, '10': 'docName'},
    {'1': 'size', '3': 3, '4': 1, '5': 4, '10': 'size'},
  ],
};

/// Descriptor for `RagIngestRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragIngestRequestDescriptor = $convert.base64Decode(
    'ChBSYWdJbmdlc3RSZXF1ZXN0Eg4KAmtiGAEgASgJUgJrYhIZCghkb2NfbmFtZRgCIAEoCVIHZG'
    '9jTmFtZRISCgRzaXplGAMgASgEUgRzaXpl');

@$core.Deprecated('Use ragIngestDataDescriptor instead')
const RagIngestData$json = {
  '1': 'RagIngestData',
  '2': [
    {'1': 'data', '3': 1, '4': 1, '5': 12, '10': 'data'},
  ],
};

/// Descriptor for `RagIngestData`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragIngestDataDescriptor =
    $convert.base64Decode('Cg1SYWdJbmdlc3REYXRhEhIKBGRhdGEYASABKAxSBGRhdGE=');

@$core.Deprecated('Use ragProgressDescriptor instead')
const RagProgress$json = {
  '1': 'RagProgress',
  '2': [
    {
      '1': 'phase',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.RagProgress.RagPhase',
      '10': 'phase'
    },
    {'1': 'done', '3': 2, '4': 1, '5': 13, '10': 'done'},
    {'1': 'total', '3': 3, '4': 1, '5': 13, '10': 'total'},
    {'1': 'detail', '3': 4, '4': 1, '5': 9, '10': 'detail'},
  ],
  '4': [RagProgress_RagPhase$json],
};

@$core.Deprecated('Use ragProgressDescriptor instead')
const RagProgress_RagPhase$json = {
  '1': 'RagPhase',
  '2': [
    {'1': 'RAG_PHASE_UNSPECIFIED', '2': 0},
    {'1': 'RAG_PHASE_RECEIVING', '2': 1},
    {'1': 'RAG_PHASE_EXTRACTING', '2': 2},
    {'1': 'RAG_PHASE_EMBEDDING', '2': 3},
  ],
};

/// Descriptor for `RagProgress`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragProgressDescriptor = $convert.base64Decode(
    'CgtSYWdQcm9ncmVzcxI0CgVwaGFzZRgBIAEoDjIeLmt3YWFpLnYxLlJhZ1Byb2dyZXNzLlJhZ1'
    'BoYXNlUgVwaGFzZRISCgRkb25lGAIgASgNUgRkb25lEhQKBXRvdGFsGAMgASgNUgV0b3RhbBIW'
    'CgZkZXRhaWwYBCABKAlSBmRldGFpbCJxCghSYWdQaGFzZRIZChVSQUdfUEhBU0VfVU5TUEVDSU'
    'ZJRUQQABIXChNSQUdfUEhBU0VfUkVDRUlWSU5HEAESGAoUUkFHX1BIQVNFX0VYVFJBQ1RJTkcQ'
    'AhIXChNSQUdfUEhBU0VfRU1CRURESU5HEAM=');

@$core.Deprecated('Use ragIngestReplyDescriptor instead')
const RagIngestReply$json = {
  '1': 'RagIngestReply',
  '2': [
    {'1': 'chunks_ingested', '3': 1, '4': 1, '5': 13, '10': 'chunksIngested'},
    {'1': 'vectors_uploaded', '3': 2, '4': 1, '5': 13, '10': 'vectorsUploaded'},
  ],
};

/// Descriptor for `RagIngestReply`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragIngestReplyDescriptor = $convert.base64Decode(
    'Cg5SYWdJbmdlc3RSZXBseRInCg9jaHVua3NfaW5nZXN0ZWQYASABKA1SDmNodW5rc0luZ2VzdG'
    'VkEikKEHZlY3RvcnNfdXBsb2FkZWQYAiABKA1SD3ZlY3RvcnNVcGxvYWRlZA==');

@$core.Deprecated('Use ragQueryRequestDescriptor instead')
const RagQueryRequest$json = {
  '1': 'RagQueryRequest',
  '2': [
    {'1': 'kb', '3': 1, '4': 1, '5': 9, '10': 'kb'},
    {'1': 'text', '3': 2, '4': 1, '5': 9, '10': 'text'},
    {'1': 'top_k', '3': 3, '4': 1, '5': 13, '10': 'topK'},
    {'1': 'min_score', '3': 4, '4': 1, '5': 1, '10': 'minScore'},
  ],
};

/// Descriptor for `RagQueryRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragQueryRequestDescriptor = $convert.base64Decode(
    'Cg9SYWdRdWVyeVJlcXVlc3QSDgoCa2IYASABKAlSAmtiEhIKBHRleHQYAiABKAlSBHRleHQSEw'
    'oFdG9wX2sYAyABKA1SBHRvcEsSGwoJbWluX3Njb3JlGAQgASgBUghtaW5TY29yZQ==');

@$core.Deprecated('Use ragChunkDescriptor instead')
const RagChunk$json = {
  '1': 'RagChunk',
  '2': [
    {'1': 'rank', '3': 1, '4': 1, '5': 13, '10': 'rank'},
    {'1': 'score', '3': 2, '4': 1, '5': 1, '10': 'score'},
    {'1': 'doc', '3': 3, '4': 1, '5': 9, '10': 'doc'},
    {'1': 'chunk_index', '3': 4, '4': 1, '5': 13, '10': 'chunkIndex'},
    {'1': 'text', '3': 5, '4': 1, '5': 9, '10': 'text'},
  ],
};

/// Descriptor for `RagChunk`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragChunkDescriptor = $convert.base64Decode(
    'CghSYWdDaHVuaxISCgRyYW5rGAEgASgNUgRyYW5rEhQKBXNjb3JlGAIgASgBUgVzY29yZRIQCg'
    'Nkb2MYAyABKAlSA2RvYxIfCgtjaHVua19pbmRleBgEIAEoDVIKY2h1bmtJbmRleBISCgR0ZXh0'
    'GAUgASgJUgR0ZXh0');

@$core.Deprecated('Use ragQueryReplyDescriptor instead')
const RagQueryReply$json = {
  '1': 'RagQueryReply',
  '2': [
    {
      '1': 'chunks',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.kwaai.v1.RagChunk',
      '10': 'chunks'
    },
  ],
};

/// Descriptor for `RagQueryReply`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragQueryReplyDescriptor = $convert.base64Decode(
    'Cg1SYWdRdWVyeVJlcGx5EioKBmNodW5rcxgBIAMoCzISLmt3YWFpLnYxLlJhZ0NodW5rUgZjaH'
    'Vua3M=');

@$core.Deprecated('Use ragDeleteRequestDescriptor instead')
const RagDeleteRequest$json = {
  '1': 'RagDeleteRequest',
  '2': [
    {'1': 'kb', '3': 1, '4': 1, '5': 9, '10': 'kb'},
    {'1': 'doc_name', '3': 2, '4': 1, '5': 9, '10': 'docName'},
  ],
};

/// Descriptor for `RagDeleteRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragDeleteRequestDescriptor = $convert.base64Decode(
    'ChBSYWdEZWxldGVSZXF1ZXN0Eg4KAmtiGAEgASgJUgJrYhIZCghkb2NfbmFtZRgCIAEoCVIHZG'
    '9jTmFtZQ==');

@$core.Deprecated('Use ragDeleteReplyDescriptor instead')
const RagDeleteReply$json = {
  '1': 'RagDeleteReply',
  '2': [
    {'1': 'chunks_deleted', '3': 1, '4': 1, '5': 13, '10': 'chunksDeleted'},
  ],
};

/// Descriptor for `RagDeleteReply`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ragDeleteReplyDescriptor = $convert.base64Decode(
    'Cg5SYWdEZWxldGVSZXBseRIlCg5jaHVua3NfZGVsZXRlZBgBIAEoDVINY2h1bmtzRGVsZXRlZA'
    '==');

@$core.Deprecated('Use dhtRecordsRequestDescriptor instead')
const DhtRecordsRequest$json = {
  '1': 'DhtRecordsRequest',
  '2': [
    {'1': 'include_values', '3': 1, '4': 1, '5': 8, '10': 'includeValues'},
    {'1': 'key_ids', '3': 2, '4': 3, '5': 9, '10': 'keyIds'},
    {'1': 'limit', '3': 3, '4': 1, '5': 13, '10': 'limit'},
  ],
};

/// Descriptor for `DhtRecordsRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List dhtRecordsRequestDescriptor = $convert.base64Decode(
    'ChFEaHRSZWNvcmRzUmVxdWVzdBIlCg5pbmNsdWRlX3ZhbHVlcxgBIAEoCFINaW5jbHVkZVZhbH'
    'VlcxIXCgdrZXlfaWRzGAIgAygJUgZrZXlJZHMSFAoFbGltaXQYAyABKA1SBWxpbWl0');

@$core.Deprecated('Use dhtRecordsReplyDescriptor instead')
const DhtRecordsReply$json = {
  '1': 'DhtRecordsReply',
  '2': [
    {'1': 'server_time', '3': 1, '4': 1, '5': 9, '10': 'serverTime'},
    {
      '1': 'records',
      '3': 2,
      '4': 3,
      '5': 11,
      '6': '.kwaai.v1.DhtRecord',
      '10': 'records'
    },
    {
      '1': 'known_keys',
      '3': 3,
      '4': 3,
      '5': 11,
      '6': '.kwaai.v1.DhtKnownKey',
      '10': 'knownKeys'
    },
    {'1': 'total_records', '3': 4, '4': 1, '5': 13, '10': 'totalRecords'},
    {'1': 'values_truncated', '3': 5, '4': 1, '5': 8, '10': 'valuesTruncated'},
  ],
};

/// Descriptor for `DhtRecordsReply`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List dhtRecordsReplyDescriptor = $convert.base64Decode(
    'Cg9EaHRSZWNvcmRzUmVwbHkSHwoLc2VydmVyX3RpbWUYASABKAlSCnNlcnZlclRpbWUSLQoHcm'
    'Vjb3JkcxgCIAMoCzITLmt3YWFpLnYxLkRodFJlY29yZFIHcmVjb3JkcxI0Cgprbm93bl9rZXlz'
    'GAMgAygLMhUua3dhYWkudjEuRGh0S25vd25LZXlSCWtub3duS2V5cxIjCg10b3RhbF9yZWNvcm'
    'RzGAQgASgNUgx0b3RhbFJlY29yZHMSKQoQdmFsdWVzX3RydW5jYXRlZBgFIAEoCFIPdmFsdWVz'
    'VHJ1bmNhdGVk');

@$core.Deprecated('Use dhtKnownKeyDescriptor instead')
const DhtKnownKey$json = {
  '1': 'DhtKnownKey',
  '2': [
    {'1': 'name', '3': 1, '4': 1, '5': 9, '10': 'name'},
    {'1': 'key_id', '3': 2, '4': 1, '5': 9, '10': 'keyId'},
  ],
};

/// Descriptor for `DhtKnownKey`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List dhtKnownKeyDescriptor = $convert.base64Decode(
    'CgtEaHRLbm93bktleRISCgRuYW1lGAEgASgJUgRuYW1lEhUKBmtleV9pZBgCIAEoCVIFa2V5SW'
    'Q=');

@$core.Deprecated('Use dhtRecordDescriptor instead')
const DhtRecord$json = {
  '1': 'DhtRecord',
  '2': [
    {'1': 'key_id', '3': 1, '4': 1, '5': 9, '10': 'keyId'},
    {'1': 'key_name', '3': 2, '4': 1, '5': 9, '10': 'keyName'},
    {
      '1': 'kind',
      '3': 3,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.DhtRecordKind',
      '10': 'kind'
    },
    {'1': 'in_cache', '3': 4, '4': 1, '5': 8, '10': 'inCache'},
    {'1': 'subkey_count', '3': 5, '4': 1, '5': 13, '10': 'subkeyCount'},
    {'1': 'value_bytes', '3': 6, '4': 1, '5': 4, '10': 'valueBytes'},
    {'1': 'expiration', '3': 7, '4': 1, '5': 1, '10': 'expiration'},
    {'1': 'expires_in_secs', '3': 8, '4': 1, '5': 1, '10': 'expiresInSecs'},
    {
      '1': 'latest_expiration',
      '3': 9,
      '4': 1,
      '5': 1,
      '9': 0,
      '10': 'latestExpiration',
      '17': true
    },
    {
      '1': 'dict_maxsize',
      '3': 10,
      '4': 1,
      '5': 4,
      '9': 1,
      '10': 'dictMaxsize',
      '17': true
    },
    {
      '1': 'value',
      '3': 11,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.DhtValueView',
      '9': 2,
      '10': 'value',
      '17': true
    },
    {
      '1': 'subkeys',
      '3': 12,
      '4': 3,
      '5': 11,
      '6': '.kwaai.v1.DhtSubkey',
      '10': 'subkeys'
    },
    {'1': 'values_truncated', '3': 13, '4': 1, '5': 8, '10': 'valuesTruncated'},
  ],
  '8': [
    {'1': '_latest_expiration'},
    {'1': '_dict_maxsize'},
    {'1': '_value'},
  ],
};

/// Descriptor for `DhtRecord`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List dhtRecordDescriptor = $convert.base64Decode(
    'CglEaHRSZWNvcmQSFQoGa2V5X2lkGAEgASgJUgVrZXlJZBIZCghrZXlfbmFtZRgCIAEoCVIHa2'
    'V5TmFtZRIrCgRraW5kGAMgASgOMhcua3dhYWkudjEuRGh0UmVjb3JkS2luZFIEa2luZBIZCghp'
    'bl9jYWNoZRgEIAEoCFIHaW5DYWNoZRIhCgxzdWJrZXlfY291bnQYBSABKA1SC3N1YmtleUNvdW'
    '50Eh8KC3ZhbHVlX2J5dGVzGAYgASgEUgp2YWx1ZUJ5dGVzEh4KCmV4cGlyYXRpb24YByABKAFS'
    'CmV4cGlyYXRpb24SJgoPZXhwaXJlc19pbl9zZWNzGAggASgBUg1leHBpcmVzSW5TZWNzEjAKEW'
    'xhdGVzdF9leHBpcmF0aW9uGAkgASgBSABSEGxhdGVzdEV4cGlyYXRpb26IAQESJgoMZGljdF9t'
    'YXhzaXplGAogASgESAFSC2RpY3RNYXhzaXpliAEBEjEKBXZhbHVlGAsgASgLMhYua3dhYWkudj'
    'EuRGh0VmFsdWVWaWV3SAJSBXZhbHVliAEBEi0KB3N1YmtleXMYDCADKAsyEy5rd2FhaS52MS5E'
    'aHRTdWJrZXlSB3N1YmtleXMSKQoQdmFsdWVzX3RydW5jYXRlZBgNIAEoCFIPdmFsdWVzVHJ1bm'
    'NhdGVkQhQKEl9sYXRlc3RfZXhwaXJhdGlvbkIPCg1fZGljdF9tYXhzaXplQggKBl92YWx1ZQ==');

@$core.Deprecated('Use dhtSubkeyDescriptor instead')
const DhtSubkey$json = {
  '1': 'DhtSubkey',
  '2': [
    {'1': 'subkey', '3': 1, '4': 1, '5': 9, '10': 'subkey'},
    {'1': 'expiration', '3': 2, '4': 1, '5': 1, '10': 'expiration'},
    {'1': 'expires_in_secs', '3': 3, '4': 1, '5': 1, '10': 'expiresInSecs'},
    {'1': 'value_bytes', '3': 4, '4': 1, '5': 4, '10': 'valueBytes'},
    {
      '1': 'value',
      '3': 5,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.DhtValueView',
      '10': 'value'
    },
  ],
};

/// Descriptor for `DhtSubkey`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List dhtSubkeyDescriptor = $convert.base64Decode(
    'CglEaHRTdWJrZXkSFgoGc3Via2V5GAEgASgJUgZzdWJrZXkSHgoKZXhwaXJhdGlvbhgCIAEoAV'
    'IKZXhwaXJhdGlvbhImCg9leHBpcmVzX2luX3NlY3MYAyABKAFSDWV4cGlyZXNJblNlY3MSHwoL'
    'dmFsdWVfYnl0ZXMYBCABKARSCnZhbHVlQnl0ZXMSLAoFdmFsdWUYBSABKAsyFi5rd2FhaS52MS'
    '5EaHRWYWx1ZVZpZXdSBXZhbHVl');

@$core.Deprecated('Use dhtValueViewDescriptor instead')
const DhtValueView$json = {
  '1': 'DhtValueView',
  '2': [
    {'1': 'msgpack_type', '3': 1, '4': 1, '5': 9, '10': 'msgpackType'},
    {'1': 'rendered', '3': 2, '4': 1, '5': 9, '10': 'rendered'},
    {'1': 'raw_bytes', '3': 3, '4': 1, '5': 4, '10': 'rawBytes'},
    {
      '1': 'ext_code',
      '3': 4,
      '4': 1,
      '5': 5,
      '9': 0,
      '10': 'extCode',
      '17': true
    },
    {'1': 'decoded', '3': 5, '4': 1, '5': 8, '10': 'decoded'},
  ],
  '8': [
    {'1': '_ext_code'},
  ],
};

/// Descriptor for `DhtValueView`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List dhtValueViewDescriptor = $convert.base64Decode(
    'CgxEaHRWYWx1ZVZpZXcSIQoMbXNncGFja190eXBlGAEgASgJUgttc2dwYWNrVHlwZRIaCghyZW'
    '5kZXJlZBgCIAEoCVIIcmVuZGVyZWQSGwoJcmF3X2J5dGVzGAMgASgEUghyYXdCeXRlcxIeCghl'
    'eHRfY29kZRgEIAEoBUgAUgdleHRDb2RliAEBEhgKB2RlY29kZWQYBSABKAhSB2RlY29kZWRCCw'
    'oJX2V4dF9jb2Rl');

@$core.Deprecated('Use chatMessageDescriptor instead')
const ChatMessage$json = {
  '1': 'ChatMessage',
  '2': [
    {'1': 'content', '3': 1, '4': 1, '5': 9, '10': 'content'},
    {'1': 'role', '3': 2, '4': 1, '5': 9, '10': 'role'},
    {
      '1': 'conversation_id',
      '3': 3,
      '4': 1,
      '5': 9,
      '9': 0,
      '10': 'conversationId',
      '17': true
    },
  ],
  '8': [
    {'1': '_conversation_id'},
  ],
};

/// Descriptor for `ChatMessage`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List chatMessageDescriptor = $convert.base64Decode(
    'CgtDaGF0TWVzc2FnZRIYCgdjb250ZW50GAEgASgJUgdjb250ZW50EhIKBHJvbGUYAiABKAlSBH'
    'JvbGUSLAoPY29udmVyc2F0aW9uX2lkGAMgASgJSABSDmNvbnZlcnNhdGlvbklkiAEBQhIKEF9j'
    'b252ZXJzYXRpb25faWQ=');

@$core.Deprecated('Use chatTokenDescriptor instead')
const ChatToken$json = {
  '1': 'ChatToken',
  '2': [
    {'1': 'text', '3': 1, '4': 1, '5': 9, '10': 'text'},
    {'1': 'done', '3': 2, '4': 1, '5': 8, '10': 'done'},
    {
      '1': 'finish_reason',
      '3': 3,
      '4': 1,
      '5': 9,
      '9': 0,
      '10': 'finishReason',
      '17': true
    },
  ],
  '8': [
    {'1': '_finish_reason'},
  ],
};

/// Descriptor for `ChatToken`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List chatTokenDescriptor = $convert.base64Decode(
    'CglDaGF0VG9rZW4SEgoEdGV4dBgBIAEoCVIEdGV4dBISCgRkb25lGAIgASgIUgRkb25lEigKDW'
    'ZpbmlzaF9yZWFzb24YAyABKAlIAFIMZmluaXNoUmVhc29uiAEBQhAKDl9maW5pc2hfcmVhc29u');

@$core.Deprecated('Use mediaOpenDescriptor instead')
const MediaOpen$json = {
  '1': 'MediaOpen',
  '2': [
    {
      '1': 'stt',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.SttTask',
      '9': 0,
      '10': 'stt'
    },
    {
      '1': 'tts',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.TtsTask',
      '9': 0,
      '10': 'tts'
    },
  ],
  '8': [
    {'1': 'task'},
  ],
};

/// Descriptor for `MediaOpen`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List mediaOpenDescriptor = $convert.base64Decode(
    'CglNZWRpYU9wZW4SJQoDc3R0GAEgASgLMhEua3dhYWkudjEuU3R0VGFza0gAUgNzdHQSJQoDdH'
    'RzGAIgASgLMhEua3dhYWkudjEuVHRzVGFza0gAUgN0dHNCBgoEdGFzaw==');

@$core.Deprecated('Use sttTaskDescriptor instead')
const SttTask$json = {
  '1': 'SttTask',
  '2': [
    {
      '1': 'language',
      '3': 1,
      '4': 1,
      '5': 9,
      '9': 0,
      '10': 'language',
      '17': true
    },
    {'1': 'partials', '3': 2, '4': 1, '5': 8, '10': 'partials'},
    {
      '1': 'vad_silence_ms',
      '3': 3,
      '4': 1,
      '5': 13,
      '9': 1,
      '10': 'vadSilenceMs',
      '17': true
    },
  ],
  '8': [
    {'1': '_language'},
    {'1': '_vad_silence_ms'},
  ],
};

/// Descriptor for `SttTask`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List sttTaskDescriptor = $convert.base64Decode(
    'CgdTdHRUYXNrEh8KCGxhbmd1YWdlGAEgASgJSABSCGxhbmd1YWdliAEBEhoKCHBhcnRpYWxzGA'
    'IgASgIUghwYXJ0aWFscxIpCg52YWRfc2lsZW5jZV9tcxgDIAEoDUgBUgx2YWRTaWxlbmNlTXOI'
    'AQFCCwoJX2xhbmd1YWdlQhEKD192YWRfc2lsZW5jZV9tcw==');

@$core.Deprecated('Use ttsTaskDescriptor instead')
const TtsTask$json = {
  '1': 'TtsTask',
  '2': [
    {'1': 'voice', '3': 1, '4': 1, '5': 9, '9': 0, '10': 'voice', '17': true},
    {'1': 'speed', '3': 2, '4': 1, '5': 2, '9': 1, '10': 'speed', '17': true},
    {
      '1': 'quick_start',
      '3': 3,
      '4': 1,
      '5': 8,
      '9': 2,
      '10': 'quickStart',
      '17': true
    },
  ],
  '8': [
    {'1': '_voice'},
    {'1': '_speed'},
    {'1': '_quick_start'},
  ],
};

/// Descriptor for `TtsTask`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ttsTaskDescriptor = $convert.base64Decode(
    'CgdUdHNUYXNrEhkKBXZvaWNlGAEgASgJSABSBXZvaWNliAEBEhkKBXNwZWVkGAIgASgCSAFSBX'
    'NwZWVkiAEBEiQKC3F1aWNrX3N0YXJ0GAMgASgISAJSCnF1aWNrU3RhcnSIAQFCCAoGX3ZvaWNl'
    'QggKBl9zcGVlZEIOCgxfcXVpY2tfc3RhcnQ=');

@$core.Deprecated('Use mediaTextDescriptor instead')
const MediaText$json = {
  '1': 'MediaText',
  '2': [
    {'1': 'text', '3': 1, '4': 1, '5': 9, '10': 'text'},
    {'1': 'end', '3': 2, '4': 1, '5': 8, '10': 'end'},
  ],
};

/// Descriptor for `MediaText`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List mediaTextDescriptor = $convert.base64Decode(
    'CglNZWRpYVRleHQSEgoEdGV4dBgBIAEoCVIEdGV4dBIQCgNlbmQYAiABKAhSA2VuZA==');

@$core.Deprecated('Use mediaChunkDescriptor instead')
const MediaChunk$json = {
  '1': 'MediaChunk',
  '2': [
    {'1': 'stream_id', '3': 1, '4': 1, '5': 13, '10': 'streamId'},
    {
      '1': 'kind',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.MediaKind',
      '10': 'kind'
    },
    {
      '1': 'format',
      '3': 3,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.MediaFormat',
      '10': 'format'
    },
    {'1': 'capture_ts_us', '3': 4, '4': 1, '5': 4, '10': 'captureTsUs'},
    {'1': 'sample_rate', '3': 5, '4': 1, '5': 13, '10': 'sampleRate'},
    {'1': 'channels', '3': 6, '4': 1, '5': 13, '10': 'channels'},
    {'1': 'width', '3': 7, '4': 1, '5': 13, '10': 'width'},
    {'1': 'height', '3': 8, '4': 1, '5': 13, '10': 'height'},
    {'1': 'end', '3': 9, '4': 1, '5': 8, '10': 'end'},
    {'1': 'data', '3': 10, '4': 1, '5': 12, '9': 0, '10': 'data'},
  ],
  '8': [
    {'1': 'payload'},
  ],
};

/// Descriptor for `MediaChunk`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List mediaChunkDescriptor = $convert.base64Decode(
    'CgpNZWRpYUNodW5rEhsKCXN0cmVhbV9pZBgBIAEoDVIIc3RyZWFtSWQSJwoEa2luZBgCIAEoDj'
    'ITLmt3YWFpLnYxLk1lZGlhS2luZFIEa2luZBItCgZmb3JtYXQYAyABKA4yFS5rd2FhaS52MS5N'
    'ZWRpYUZvcm1hdFIGZm9ybWF0EiIKDWNhcHR1cmVfdHNfdXMYBCABKARSC2NhcHR1cmVUc1VzEh'
    '8KC3NhbXBsZV9yYXRlGAUgASgNUgpzYW1wbGVSYXRlEhoKCGNoYW5uZWxzGAYgASgNUghjaGFu'
    'bmVscxIUCgV3aWR0aBgHIAEoDVIFd2lkdGgSFgoGaGVpZ2h0GAggASgNUgZoZWlnaHQSEAoDZW'
    '5kGAkgASgIUgNlbmQSFAoEZGF0YRgKIAEoDEgAUgRkYXRhQgkKB3BheWxvYWQ=');

@$core.Deprecated('Use mediaEventDescriptor instead')
const MediaEvent$json = {
  '1': 'MediaEvent',
  '2': [
    {
      '1': 'kind',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.kwaai.v1.MediaEventKind',
      '10': 'kind'
    },
    {'1': 'text', '3': 2, '4': 1, '5': 9, '10': 'text'},
    {'1': 't_ms', '3': 3, '4': 1, '5': 4, '10': 'tMs'},
    {'1': 'stream_id', '3': 4, '4': 1, '5': 13, '10': 'streamId'},
    {'1': 'done', '3': 5, '4': 1, '5': 4, '10': 'done'},
    {'1': 'total', '3': 6, '4': 1, '5': 4, '10': 'total'},
  ],
};

/// Descriptor for `MediaEvent`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List mediaEventDescriptor = $convert.base64Decode(
    'CgpNZWRpYUV2ZW50EiwKBGtpbmQYASABKA4yGC5rd2FhaS52MS5NZWRpYUV2ZW50S2luZFIEa2'
    'luZBISCgR0ZXh0GAIgASgJUgR0ZXh0EhEKBHRfbXMYAyABKARSA3RNcxIbCglzdHJlYW1faWQY'
    'BCABKA1SCHN0cmVhbUlkEhIKBGRvbmUYBSABKARSBGRvbmUSFAoFdG90YWwYBiABKARSBXRvdG'
    'Fs');

@$core.Deprecated('Use mediaStatusRequestDescriptor instead')
const MediaStatusRequest$json = {
  '1': 'MediaStatusRequest',
  '2': [
    {'1': 'fetch_models', '3': 1, '4': 1, '5': 8, '10': 'fetchModels'},
    {
      '1': 'tts_voice',
      '3': 2,
      '4': 1,
      '5': 9,
      '9': 0,
      '10': 'ttsVoice',
      '17': true
    },
  ],
  '8': [
    {'1': '_tts_voice'},
  ],
};

/// Descriptor for `MediaStatusRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List mediaStatusRequestDescriptor = $convert.base64Decode(
    'ChJNZWRpYVN0YXR1c1JlcXVlc3QSIQoMZmV0Y2hfbW9kZWxzGAEgASgIUgtmZXRjaE1vZGVscx'
    'IgCgl0dHNfdm9pY2UYAiABKAlIAFIIdHRzVm9pY2WIAQFCDAoKX3R0c192b2ljZQ==');

@$core.Deprecated('Use mediaStatusDescriptor instead')
const MediaStatus$json = {
  '1': 'MediaStatus',
  '2': [
    {'1': 'available', '3': 1, '4': 1, '5': 8, '10': 'available'},
    {'1': 'worker_running', '3': 2, '4': 1, '5': 8, '10': 'workerRunning'},
    {
      '1': 'stt_models_present',
      '3': 3,
      '4': 1,
      '5': 8,
      '10': 'sttModelsPresent'
    },
    {
      '1': 'tts_models_present',
      '3': 4,
      '4': 1,
      '5': 8,
      '10': 'ttsModelsPresent'
    },
    {'1': 'stt_loaded', '3': 5, '4': 1, '5': 8, '10': 'sttLoaded'},
    {'1': 'tts_loaded', '3': 6, '4': 1, '5': 8, '10': 'ttsLoaded'},
    {'1': 'stt_model', '3': 7, '4': 1, '5': 9, '10': 'sttModel'},
    {'1': 'tts_voice', '3': 8, '4': 1, '5': 9, '10': 'ttsVoice'},
  ],
};

/// Descriptor for `MediaStatus`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List mediaStatusDescriptor = $convert.base64Decode(
    'CgtNZWRpYVN0YXR1cxIcCglhdmFpbGFibGUYASABKAhSCWF2YWlsYWJsZRIlCg53b3JrZXJfcn'
    'VubmluZxgCIAEoCFINd29ya2VyUnVubmluZxIsChJzdHRfbW9kZWxzX3ByZXNlbnQYAyABKAhS'
    'EHN0dE1vZGVsc1ByZXNlbnQSLAoSdHRzX21vZGVsc19wcmVzZW50GAQgASgIUhB0dHNNb2RlbH'
    'NQcmVzZW50Eh0KCnN0dF9sb2FkZWQYBSABKAhSCXN0dExvYWRlZBIdCgp0dHNfbG9hZGVkGAYg'
    'ASgIUgl0dHNMb2FkZWQSGwoJc3R0X21vZGVsGAcgASgJUghzdHRNb2RlbBIbCgl0dHNfdm9pY2'
    'UYCCABKAlSCHR0c1ZvaWNl');

@$core.Deprecated('Use workerInDescriptor instead')
const WorkerIn$json = {
  '1': 'WorkerIn',
  '2': [
    {
      '1': 'open',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaOpen',
      '9': 0,
      '10': 'open'
    },
    {
      '1': 'chunk',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaChunk',
      '9': 0,
      '10': 'chunk'
    },
    {
      '1': 'text',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaText',
      '9': 0,
      '10': 'text'
    },
  ],
  '8': [
    {'1': 'body'},
  ],
};

/// Descriptor for `WorkerIn`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List workerInDescriptor = $convert.base64Decode(
    'CghXb3JrZXJJbhIpCgRvcGVuGAEgASgLMhMua3dhYWkudjEuTWVkaWFPcGVuSABSBG9wZW4SLA'
    'oFY2h1bmsYAiABKAsyFC5rd2FhaS52MS5NZWRpYUNodW5rSABSBWNodW5rEikKBHRleHQYAyAB'
    'KAsyEy5rd2FhaS52MS5NZWRpYVRleHRIAFIEdGV4dEIGCgRib2R5');

@$core.Deprecated('Use workerOutDescriptor instead')
const WorkerOut$json = {
  '1': 'WorkerOut',
  '2': [
    {
      '1': 'event',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaEvent',
      '9': 0,
      '10': 'event'
    },
    {
      '1': 'chunk',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaChunk',
      '9': 0,
      '10': 'chunk'
    },
    {
      '1': 'status',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.kwaai.v1.MediaStatus',
      '9': 0,
      '10': 'status'
    },
  ],
  '8': [
    {'1': 'body'},
  ],
};

/// Descriptor for `WorkerOut`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List workerOutDescriptor = $convert.base64Decode(
    'CglXb3JrZXJPdXQSLAoFZXZlbnQYASABKAsyFC5rd2FhaS52MS5NZWRpYUV2ZW50SABSBWV2ZW'
    '50EiwKBWNodW5rGAIgASgLMhQua3dhYWkudjEuTWVkaWFDaHVua0gAUgVjaHVuaxIvCgZzdGF0'
    'dXMYAyABKAsyFS5rd2FhaS52MS5NZWRpYVN0YXR1c0gAUgZzdGF0dXNCBgoEYm9keQ==');

@$core.Deprecated('Use downloadsRequestDescriptor instead')
const DownloadsRequest$json = {
  '1': 'DownloadsRequest',
  '2': [
    {'1': 'subscribe', '3': 1, '4': 1, '5': 8, '10': 'subscribe'},
  ],
};

/// Descriptor for `DownloadsRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List downloadsRequestDescriptor = $convert.base64Decode(
    'ChBEb3dubG9hZHNSZXF1ZXN0EhwKCXN1YnNjcmliZRgBIAEoCFIJc3Vic2NyaWJl');

@$core.Deprecated('Use downloadsUpdateDescriptor instead')
const DownloadsUpdate$json = {
  '1': 'DownloadsUpdate',
  '2': [
    {
      '1': 'downloads',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.kwaai.v1.Download',
      '10': 'downloads'
    },
  ],
};

/// Descriptor for `DownloadsUpdate`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List downloadsUpdateDescriptor = $convert.base64Decode(
    'Cg9Eb3dubG9hZHNVcGRhdGUSMAoJZG93bmxvYWRzGAEgAygLMhIua3dhYWkudjEuRG93bmxvYW'
    'RSCWRvd25sb2Fkcw==');

@$core.Deprecated('Use downloadDescriptor instead')
const Download$json = {
  '1': 'Download',
  '2': [
    {'1': 'label', '3': 1, '4': 1, '5': 9, '10': 'label'},
    {'1': 'file', '3': 2, '4': 1, '5': 9, '10': 'file'},
    {'1': 'file_index', '3': 3, '4': 1, '5': 13, '10': 'fileIndex'},
    {'1': 'file_count', '3': 4, '4': 1, '5': 13, '10': 'fileCount'},
    {'1': 'done', '3': 5, '4': 1, '5': 4, '10': 'done'},
    {'1': 'total', '3': 6, '4': 1, '5': 4, '10': 'total'},
    {'1': 'started_unix', '3': 7, '4': 1, '5': 4, '10': 'startedUnix'},
    {'1': 'error', '3': 8, '4': 1, '5': 9, '9': 0, '10': 'error', '17': true},
  ],
  '8': [
    {'1': '_error'},
  ],
};

/// Descriptor for `Download`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List downloadDescriptor = $convert.base64Decode(
    'CghEb3dubG9hZBIUCgVsYWJlbBgBIAEoCVIFbGFiZWwSEgoEZmlsZRgCIAEoCVIEZmlsZRIdCg'
    'pmaWxlX2luZGV4GAMgASgNUglmaWxlSW5kZXgSHQoKZmlsZV9jb3VudBgEIAEoDVIJZmlsZUNv'
    'dW50EhIKBGRvbmUYBSABKARSBGRvbmUSFAoFdG90YWwYBiABKARSBXRvdGFsEiEKDHN0YXJ0ZW'
    'RfdW5peBgHIAEoBFILc3RhcnRlZFVuaXgSGQoFZXJyb3IYCCABKAlIAFIFZXJyb3KIAQFCCAoG'
    'X2Vycm9y');
