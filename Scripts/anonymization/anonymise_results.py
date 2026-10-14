import argparse
import csv
import hashlib
from pathlib import Path
import tempfile
import os

EXPECTED_HEADERS = [
    'Neptunkód', 'Vezetéknév', 'Utónév', 'Bejegyzés értéke',
    'Bejegyzés típusa', 'Korábbi eredmény', 'Részpontszám', 'Pontszám',
]


def anonymize_value(value, salt):
    if not value or value == '-':
        return '-'
    return hashlib.sha256(f'{salt}:{value}'.encode()).hexdigest()[:12]


def process(input_path, output_path, salt, delimiter=None,
            encoding='utf-8-sig', name_order='last-first'):
    input_path, output_path = Path(input_path), Path(output_path)
    if input_path.resolve() == output_path.resolve():
        raise ValueError('Input and output must be different files.')
    temp_path = None
    try:
        with input_path.open(newline='', encoding=encoding) as infile:
            if delimiter is None:
                sample = infile.read(65536)
                infile.seek(0)
                delimiter = csv.Sniffer().sniff(sample, delimiters=';,\t').delimiter
            reader = csv.DictReader(infile, delimiter=delimiter)
            expected = EXPECTED_HEADERS
            if reader.fieldnames is None or len(reader.fieldnames) != len(expected) or set(reader.fieldnames) != set(expected):
                raise ValueError(f'Expected exactly these headers: {expected!r}')
            last, first = 'Vezetéknév', 'Utónév'
            fields = [field for field in reader.fieldnames if field not in (last, first)]
            fields.insert(0, 'username_ref')
            with tempfile.NamedTemporaryFile(mode='w', newline='', encoding='utf-8-sig',
                                             dir=output_path.parent, delete=False) as outfile:
                temp_path = Path(outfile.name)
                writer = csv.DictWriter(outfile, fieldnames=fields, delimiter=delimiter)
                writer.writeheader()
                count = 0
                for row in reader:
                    if None in row or any(value is None for value in row.values()):
                        raise ValueError(f'Malformed CSV record ending at line {reader.line_num}.')
                    parts = [row[last], row[first]] if name_order == 'last-first' else [row[first], row[last]]
                    full_name = ' '.join(part for part in parts if part and part != '-')
                    row.pop(last)
                    row.pop(first)
                    row['username_ref'] = anonymize_value(full_name, salt)
                    row['Neptunkód'] = anonymize_value(row['Neptunkód'], salt)
                    writer.writerow(row)
                    count += 1
        os.replace(temp_path, output_path)
        return count
    finally:
        if temp_path is not None:
            temp_path.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('input', type=Path)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--salt-file', type=Path, default=Path('.anonymize_salt'))
    parser.add_argument('--delimiter', choices=[';', ',', '\t'])
    parser.add_argument('--encoding', default='utf-8-sig')
    parser.add_argument('--name-order', choices=['last-first', 'first-last'], default='last-first')
    args = parser.parse_args()
    try:
        salt = args.salt_file.read_text(encoding='utf-8').strip()
        if not salt:
            raise ValueError('Salt file is empty.')
        output = args.output or args.input.with_name(args.input.stem + '_hash.csv')
        if output.exists():
            raise ValueError('Output already exists. Use --output with a new filename.')
        count = process(args.input, output, salt, args.delimiter,
                        args.encoding, args.name_order)
    except (OSError, ValueError, csv.Error, UnicodeError) as error:
        parser.exit(1, f'Error: {error}\n')
    print(f'Wrote {count} records to {output}')


if __name__ == '__main__':
    main()
